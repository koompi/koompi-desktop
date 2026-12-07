#!/usr/bin/env bash
# The island's Ask page and the Translate page after it (docs/design/island-2026-11.md 4.7, 8). The real Island
# scope runs in a probe shell, Hyprland nested in a headless KWin on a private bus and its own runtime dir, real keys
# through wtype. Nothing reaches the network: the model is a loopback fixture that speaks the OpenAI stream, and
# `trans` is a PATH shim that records its argv and prints a canned line. It checks:
#   - Hyprland registers Super+O, and its dispatcher opens Ask with the field focused; "hi" and Enter make one
#     request and the answer shows, with the model
#   - Escape during a slow answer cancels it and the island stays; a second Escape closes it
#   - the page row is five glyphs, Translate's after Ask's; Tab in Ask's field goes to Translate and Tab there back
#   - Translate: typing sends nothing, Enter runs trans once with the text and the configured languages and shows
#     the result, and Copy copies it; a second Enter while one runs leaves one process; a failing trans says so and
#     keeps the text
#   - Ctrl+5 and Ctrl+4 reach Translate and Ask with the cursor in the field, and what is typed in each stays;
#     Escape closes Translate's language list, then the island; Super+O on Translate opens Ask
#   - policies.ai 0: `island page ask` and `island page translate` leave the island shut, neither is in the row,
#     and Ctrl+4 and Ctrl+5 do nothing
# and, statically, that the old sidebar directory, the translator's config block and its Settings switch are gone,
# and that Ask's last button hands the thread to the assistant window.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# the names are assembled so this file is not itself a hit for the acceptance grep
tab="translator"
side="Left"
[[ -e "$SHELL_ROOT/modules/koompi/sidebar$side" ]] && bad "modules/koompi/sidebar$side still exists"
hits="$(grep -rn "sidebar[.]$tab\|sidebar$side[.]$tab\|${tab}Enabled" "$SHELL_ROOT" "$HYPR")" && bad "the sidebar's $tab is still named: $hits"
ask="$SHELL_ROOT/modules/koompi/island/pages/ask/AskView.qml"
grep -qF 'Translation.tr("Open in window")' "$ask" && grep -qF 'IntelligenceContext.openChat()' "$ask" \
    || bad "Ask's last button does not read 'Open in window' and hand the thread to IntelligenceContext.openChat()"
(( $(grep -c 'property JsonObject translator' "$SHELL_ROOT/modules/common/Config.qml") == 1 )) \
    || bad "Config.qml has a translator block besides language.translator"
grep -q "Enable translator" "$SHELL_ROOT/modules/settings/interface/SidebarsSection.qml" && bad "Settings still offers 'Enable translator'"
binds="$(grep -rhE 'hl\.bind\("SUPER \+ O"' "$HYPR")"
[[ "$binds" == 'hl.bind("SUPER + O", hl.dsp.global("quickshell:islandAsk"), { description = "Shell: Island - ask" })' ]] \
    || bad "SUPER + O is not bound once to quickshell:islandAsk with its description: '$binds'"
grep -qF 'hl.bind("SUPER + O"' "$HYPR/hyprland/keybinds_island.lua" 2> /dev/null || bad "SUPER + O is not in keybinds_island.lua"
grep -qx 'require("hyprland.keybinds_island")' "$HYPR/hyprland.lua" || bad "hyprland.lua does not require hyprland.keybinds_island"
allow="$(awk -F'\t' '$1 == "dots/.config/hypr/hyprland/keybinds.lua" { print $2 }' "$REPO_ROOT/tests/file-length-allow.txt")"
[[ -n "$allow" ]] && (( $(wc -l < "$HYPR/hyprland/keybinds.lua") <= allow )) || bad "keybinds.lua grew past its allow-list row ($allow)"
(( failed )) || echo "ok   static: no sidebar directory, translator block or switch; Ask opens the window; SUPER + O bound once, in keybinds_island.lua; keybinds.lua not grown"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype python3; do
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
ln -s "$HYPR/hyprland/keybinds_island.lua" "$HOME_DIR/.config/hypr/hyprland/keybinds_island.lua"

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds_island")
LUA

cat > "$WORK/fake.py" <<'PY'
import http.server, json, os, sys, time
port_file, log_path, mode_path = sys.argv[1:4]
log = open(log_path, "a")
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        self.send_response(404); self.end_headers()
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        log.write(json.dumps({"path": self.path, "messages": len(json.loads(body or b"{}").get("messages", []))}) + "\n"); log.flush()
        if os.path.exists(mode_path) and open(mode_path).read().strip() == "slow":
            time.sleep(90)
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
python3 -I "$WORK/fake.py" "$WORK/port" "$WORK/requests.jsonl" "$WORK/ai.mode" &
server_pid=$!
for _ in $(seq 1 50); do [[ -s "$WORK/port" ]] && break; sleep 0.1; done
[[ -s "$WORK/port" ]] || fail "setup: the fixture model did not start"

jq -n --arg port "$(cat "$WORK/port")" '{
    windows: { workspaceHelp: false },
    policies: { ai: 1 },
    language: { translator: { engine: "google", sourceLanguage: "en", targetLanguage: "km" } },
    ai: { tool: "none", restoreSession: false, memory: { enable: false },
          extraModels: [{ model: "fixture-llm", name: "Fixture Model", endpoint: "http://127.0.0.1:\($port)/v1/chat/completions",
                          api_format: "openai", requires_key: false }] } }' > "$HOME_DIR/.config/koompi/config.json"

# the canned list stands in for `trans -list-all`; everything else is a translation, recorded and answered
cat > "$WORK/bin/trans" <<'SH'
#!/usr/bin/env bash
if [[ " $* " == *" -list-all "* ]]; then
    printf '%s\n' 'en         English                        English' 'km         Khmer                          ភាសាខ្មែរ'
    exit 0
fi
printf '%s\n' "$*" >> "$WORK/trans.argv"
echo "$$" >> "$WORK/trans.pids"
case "$(cat "$WORK/trans.mode" 2> /dev/null)" in
    slow) exec sleep 60 ;;
    fail) exit 3 ;;
esac
echo "CANNED-TRANSLATION"
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/ask_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island

ShellRoot {
    Island { id: island }

    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
    }
    function named(name) {
        const out = [];
        walk(island.window?.contentItem, out);
        return out.find(i => i.objectName === name) ?? null;
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return Config.ready + " " + (Ai.models["fixture-llm"] !== undefined); }
        function pick(): string { Ai.setModel("fixture-llm", false, true); return Ai.currentModelId; }
        // a focus scope holds activeFocus along with its child, so the deepest holder is the item typed into
        function focused(): string {
            const out = [];
            walk(island.window?.contentItem, out);
            const held = out.filter(i => i.activeFocus);
            return held.length > 0 ? (held[held.length - 1].objectName || "unnamed") : "none";
        }
        function text(name: string): string { return named(name)?.text ?? "missing"; }
        function active(): string { return String(Ai.requestActive); }
        function policy(value: int): void { Config.options.policies.ai = value; }
        // the page row's marks, then the one on its plate: "media day timer ask translate|ask"
        function row(): string {
            const out = [];
            walk(island.window?.contentItem, out);
            const marks = out.filter(i => i.modelData?.icon !== undefined && i.weight !== undefined && i.visible);
            return marks.map(m => m.modelData.id).join(" ") + "|" + marks.filter(m => m.weight >= 0.999).map(m => m.modelData.id).join(" ");
        }
        // a click on a named button, as the pointer would: the nested session has none
        function press(name: string): string {
            const b = named(name);
            if (!b || !b.visible || !b.enabled) return "not pressable";
            b.clicked();
            return "ok";
        }
        function clip(): string { return Quickshell.clipboardText; }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p ask_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p ask_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
prop() { qs -p ask_probe.qml ipc prop get island "$1" 2> /dev/null < /dev/null; }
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

# a key typed through wtype never reaches a compositor bind, so the chord is read from `hyprctl binds` and its
# dispatcher, the one the static check pins, is run the way the cheatsheet runs a row
hyprctl binds -j | jq -e 'any(.[]; .description == "Shell: Island - ask" and .modmask == 64 and (.key | ascii_downcase) == "o")' \
    > /dev/null && note chord registered || note chord missing
hyprctl dispatch 'hl.dsp.global("quickshell:islandAsk")' > /dev/null 2>&1
sleep 0.8
note super_o "$(prop state) $(prop current) $(call probe focused)"
keys hi -k Return
for _ in $(seq 1 40); do [[ "$(call probe text askAnswer)" == FIXTURE-ANSWER-42 ]] && break; sleep 0.25; done
sleep 1
note answer "$(call probe text askAnswer)"
note requests "$(lines "$WORK/requests.jsonl")"
note where "$(call probe text askWhere)"

echo slow > "$WORK/ai.mode"
keys again -k Return
sleep 1.5
note slow_active "$(call probe active) $(lines "$WORK/requests.jsonl")"
keys -k Escape
sleep 0.8
note escape_once "$(call probe active) $(prop state)"
keys -k Escape
sleep 0.8
note escape_twice "$(prop state)"

call island page ask
sleep 0.8
note ipc_ask "$(prop state) $(prop current) $(call probe focused)"
note row "$(call probe row)"

keys -k Tab
sleep 0.5
note tab "$(prop current) $(call probe focused) $(call probe text translateOnline)"
note tab_row "$(call probe row)"
keys hello
sleep 1.5
note typed "$(lines "$WORK/trans.argv")"
keys -k Return
for _ in $(seq 1 20); do [[ "$(call probe text translateResult)" == CANNED-TRANSLATION ]] && break; sleep 0.25; done
note translated "$(lines "$WORK/trans.argv") $(call probe text translateResult)"
note argv "$(tail -1 "$WORK/trans.argv")"
note copy "$(call probe press translateCopy)"
sleep 0.5
note copied "$(call probe clip) | $(timeout 3 wl-paste -n 2> /dev/null)"

echo slow > "$WORK/trans.mode"
keys -k Return
keys -k Return
sleep 0.8
alive=0
while read -r pid; do kill -0 "$pid" 2> /dev/null && alive=$((alive + 1)); done < <(tail -2 "$WORK/trans.pids")
note one_process "$(lines "$WORK/trans.pids") alive=$alive"

echo fail > "$WORK/trans.mode"
keys -k Return
sleep 1
note failed "$(call probe text translateResult) | $(call probe text translateSource)"
keys -k Tab
note back "$(prop current) $(call probe focused)"

# Ctrl+5 and Ctrl+4 reach Translate and Ask by their place in the row; what is typed in either stays
keys kept
keys -M ctrl -k 5 -m ctrl
note ctrl5 "$(prop current) $(call probe focused) $(call probe row)"
keys -M ctrl -k 3 -m ctrl
note ctrl3 "$(prop current)"
keys -M ctrl -k 4 -m ctrl
note ctrl4 "$(prop current) $(call probe focused) $(call probe text askField)"
keys -k Tab
note kept "$(prop current) $(call probe text translateSource)"

# Escape on Translate: the language list first, then the island
note pick "$(call probe press sourceLanguage)"
sleep 0.5
note picking "$(call probe focused)"
keys -k Escape
note escape_list "$(prop state) $(prop current) $(call probe focused)"
keys -k Escape
note escape_page "$(prop state)"

# Super+O from Translate opens Ask
call island page translate
sleep 0.8
hyprctl dispatch 'hl.dsp.global("quickshell:islandAsk")' > /dev/null 2>&1
sleep 0.8
note super_o_translate "$(prop current) $(call probe focused)"
keys -k Escape
sleep 0.8

call probe policy 0
sleep 1
call island page ask
sleep 0.8
note policy_off "$(prop state)"
call island page translate
sleep 0.8
note policy_off_translate "$(prop state)"
call island open
sleep 0.8
note policy_off_row "$(prop current) $(call probe row)"
keys -M ctrl -k 4 -m ctrl
keys -M ctrl -k 5 -m ctrl
note policy_off_keys "$(prop state) $(prop current)"
keys -k Escape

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
expect chord "registered" "Hyprland registers Super+O as \"Shell: Island - ask\""
expect super_o "open ask askField" "Super+O's dispatcher opens Ask with the field focused"
expect answer "FIXTURE-ANSWER-42" "hi and Enter: the answer shows under the question"
expect requests "1" "hi and Enter: exactly one request reached the model"
expect where "Fixture Model · On this computer" "the footer names the model and where it runs"
expect slow_active "true 2" "a second question is in flight"
expect escape_once "false open" "Escape during an answer cancels it and the island stays"
expect escape_twice "rest" "a second Escape closes the island"
expect ipc_ask "open ask askField" "island page ask: the field has focus"
expect row "media day timer ask translate|ask" "the page row is five glyphs, Translate after Ask, Ask's on the plate"
expect tab "translate translateSource Online: Google" "Tab in Ask's field goes to the Translate page, which says it is online before anything is sent"
expect tab_row "media day timer ask translate|translate" "Translate's glyph is on the plate"
expect typed "0" "typing sends nothing to trans"
expect translated "1 CANNED-TRANSLATION" "Enter runs trans once and shows the result"
expect argv "-brief -no-bidi -engine google -source en -target km -- hello" "trans gets the text and the configured engine and languages"
expect copied "CANNED-TRANSLATION | CANNED-TRANSLATION" "Copy puts the result on the clipboard"
expect one_process "3 alive=1" "a second Enter while one runs leaves one process"
expect failed "Could not translate. Check the connection. | hello" "a failing trans says so and keeps the source text"
expect back "ask askField" "Tab in Translate's field returns to Ask"
expect ctrl5 "translate translateSource media day timer ask translate|translate" "Ctrl+5 from Ask's field: Translate, the cursor in its field, its glyph on the plate"
expect ctrl3 "timer" "Ctrl+3: Timer"
expect ctrl4 "ask askField kept" "Ctrl+4: Ask, the cursor in its field, what was typed there still there"
expect kept "translate hello" "Translate's text is still there after the round"
expect picking "languageFilter" "a language button opens the list with the cursor in its filter"
expect escape_list "open translate translateSource" "Escape in the list closes the list; the island stays, the cursor back in the field"
expect escape_page "rest" "Escape on the Translate page closes the island"
expect super_o_translate "ask askField" "Super+O on Translate opens Ask with the cursor in the field"
expect policy_off "rest" "policies.ai 0: island page ask leaves the island shut"
expect policy_off_translate "rest" "policies.ai 0: island page translate leaves it shut too"
expect policy_off_row "day media day timer|day" "policies.ai 0: neither Ask nor Translate is in the row"
expect policy_off_keys "open day" "policies.ai 0: Ctrl+4 and Ctrl+5 do nothing"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain" | grep -E 'island|ask' )"
[[ -z "$errors" ]] || bad "the island logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   island Ask and Translate: one request per Enter, cancel then close, Translate the fifth page by Tab and Ctrl+5, one trans per request, online said first, the result copied, text kept across pages, both off with policies.ai 0"
