#!/usr/bin/env bash
# The assistant window by keyboard (job Z2; the founder, 2026-12-05: "everything on this desktop must have keyboard
# shortcuts to all things"). The real Intelligence window runs in tests/qml/keyboard_assistant_probe.qml, Hyprland
# nested in a headless KWin on a private bus with a HOME and runtime dir of its own; keys are real, from wtype. Nothing
# reaches the network: the model is a loopback fixture that answers with a code block. It checks:
#   - Tab is one loop through everything: the composer, send, attach, the model, the starters or the conversation, the
#     rail, New chat, Close and back to the composer; Shift+Tab is the same loop backwards and types no tab
#   - Enter in the composer sends, Shift+Enter makes a new line
#   - the conversation is one stop: the current message wears the ring, Up and Down move between messages and keep
#     the one with the keys on screen, Tab goes on into that message's controls
#   - a code block's Copy takes Enter and Space; a code block and an answer's words pass Tab, Shift+Tab and Ctrl+Tab on
#     and type nothing
#   - an approval card's Reject and Allow are reached by Tab and Reject answers Enter and Space
#   - a rail icon answers Enter, New chat answers Space, a message deleted by key hands the keys to the next one
#   - scrolled up, Scroll to Bottom is reached by Tab and answers Enter and Space, leaving the keys on the newest message
#   - in the model picker Down past the last model reaches Add a provider, ringed, and Up goes back; Enter and Space on
#     it open Settings on the AI page (koompi-settings is a stub that writes down the page) and close the picker
#   - the ring is in the card's text colour, dark and light; Escape leaves the conversation, then closes the window
# KA_SHOTS=<dir> keeps crops of the nested output, light and dark.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype python3 curl; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/ka.XXXXXX)"
server_pid=""
trap '[[ -n $server_pid ]] && kill "$server_pid" 2> /dev/null; (( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"; rm -rf "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
cp "$REPO_ROOT/tests/qml/keyboard_assistant_probe.qml" "$WORK/shell/ka_probe.qml"
for entry in lib variables.lua keybinds.lua; do ln -s "$HYPR/hyprland/$entry" "$HOME_DIR/.config/hypr/hyprland/$entry"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds")
LUA

# the model: every turn is answered with a few words and a code block
cat > "$WORK/fake.py" <<'PY'
import http.server, json, sys
port_file, log_path = sys.argv[1:3]
log = open(log_path, "a")
ANSWER = "Here it is.\n\n```bash\necho fixture\n```\n\nThat prints a word."
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    # the status line asks whether a model on this machine is listening
    def do_GET(self):
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers()
        self.wfile.write(json.dumps({"object": "list", "data": [{"id": "fixture-llm", "object": "model"}]}).encode())
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        log.write(json.dumps({"path": self.path, "messages": len(json.loads(body or b"{}").get("messages", []))}) + "\n"); log.flush()
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream"); self.end_headers()
        chunks = [{"choices": [{"index": 0, "finish_reason": None, "delta": {"content": ANSWER}}]},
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
# only the fixture answers; the keyring is never asked and no service restarted
printf '#!/usr/bin/env bash\n[[ " $* " == *" http://127.0.0.1:%s/"* ]] || exit 7\nexec %q "$@"\n' "$(cat "$WORK/port")" "$(command -v curl)" > "$WORK/bin/curl"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/secret-tool"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/systemctl"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*
# Settings, as the picker's Add a provider opens it: the page asked for is written down, no window opens
mkdir -p "$HOME_DIR/.local/bin"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$WORK/settings-opened" > "$HOME_DIR/.local/bin/koompi-settings"
chmod +x "$HOME_DIR/.local/bin/koompi-settings"

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p ka_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p ka_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first
keys() { wtype -k Shift_R "$@"; sleep 0.6; }
tab() { keys -k Tab; }
backtab() { keys -M shift -k Tab -m shift; }
lines() { wc -l < "$1" 2> /dev/null || echo 0; }
# $1 key name, $2 presses: the names of the items the keys land on, one press at a time
walk() {
    local seen="" _
    for _ in $(seq 1 "$2"); do
        if [[ $1 == back ]]; then backtab; else tab; fi
        seen+="$(call probe focused),"
    done
    printf '%s' "${seen%,}"
}
# Tab until the keys are on $1, at most $2 presses
tab_to() {
    local _
    for _ in $(seq 1 "${2:-30}"); do
        [[ $(call probe focused) == "$1" ]] && return 0
        tab
    done
    [[ $(call probe focused) == "$1" ]]
}
# Tab until the keys are on a message, whichever one
to_message() {
    local _
    for _ in $(seq 1 6); do
        [[ $(call probe focused) == message:* ]] && return 0
        tab
    done
}
for _ in $(seq 1 80); do [[ "$(call probe ready)" == "true true" ]] && break; sleep 0.5; done
model="$(call probe pick)"
note model "$model"
if [[ "$model" != fixture-llm ]]; then
    kill "$qs_pid" 2> /dev/null; hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1; sleep 1; exit 0
fi
sleep 1
call intelligence open
sleep 1.5
note open "$(call probe state) $(call probe focused)"

# an empty chat, with words typed: the loop both ways, and Shift+Tab types nothing
keys -k h -k e -k l -k l -k o
note empty_forward "$(walk tab 15)"
note empty_back "$(walk back 15)"
note empty_text "$(call probe composerText)"
backtab
note backtab_from_composer "$(call probe focused) $(call probe composerText)"
tab
note tab_home "$(call probe focused)"
tab
note send_focus "$(call probe focused) $(call probe ring)"

# Shift+Enter is a new line; Enter sends
backtab
keys -M shift -k Return -m shift -k x
note shift_enter "$(call probe composerText) $(lines "$WORK/requests.jsonl")"
keys -M ctrl -k a -m ctrl -k BackSpace -k h -k i
keys -k Return
for _ in $(seq 1 40); do [[ "$(lines "$WORK/requests.jsonl")" -ge 1 && "$(call probe messages)" -ge 2 ]] && break; sleep 0.25; done
sleep 1.5
note sent "$(lines "$WORK/requests.jsonl") $(call probe messages) $(call probe composerText)"

# with a conversation: the loop both ways
note convo_forward "$(walk tab 20)"
note convo_back "$(walk back 20)"

# the conversation: the newest message, then Up and Down
tab_to "message:1" 6
note message_focus "$(call probe focused) $(call probe ring) $(call probe current)"
keys -k Up
note up "$(call probe focused) $(call probe current) $(call probe ring)"
keys -k Down
note down "$(call probe focused) $(call probe current)"

# a code block's Copy: Enter, then Space
tab
note copy_focus "$(call probe focused) $(call probe ring)"
keys -k Return
note copy_enter "$(call probe copied) $(call probe focused)"
sleep 1.8
note copy_reset "$(call probe copied)"
keys -k space
note copy_space "$(call probe copied) $(call probe focused)"

# a code block and an answer's words, clicked into, pass Tab, Shift+Tab and Ctrl+Tab on
code="$(call probe codeText)"
note code_click "$(call probe focusCode)"
tab
note code_tab "$(call probe focused) $([[ "$(call probe codeText)" == "$code" ]] && echo same || echo changed)"
call probe focusCode > /dev/null
backtab
note code_backtab "$(call probe focused) $([[ "$(call probe codeText)" == "$code" ]] && echo same || echo changed)"
call probe focusCode > /dev/null
keys -M ctrl -k Tab -m ctrl
note code_ctrl_tab "$(call probe state)"
keys -M ctrl -k 1 -m ctrl
sleep 0.8
note code_after "$([[ "$(call probe codeText)" == "$code" ]] && echo same || echo changed)"
answer="$(call probe answerText)"
note answer_click "$(call probe focusAnswer)"
tab
note answer_tab "$(call probe focused) $([[ "$(call probe answerText)" == "$answer" ]] && echo same || echo changed)"

# an approval card: Tab reaches Reject and the Allow buttons; Reject answers Enter, then Space
note pend "$(call probe pend)"
sleep 1.5
call intelligence open
keys -k Escape
note composer_again "$(call probe focused)"
tab_to "message:2" 6
note card_message "$(call probe focused) $(call probe current)"
tab
note card_first "$(call probe focused)"
tab
note reject_focus "$(call probe focused) $(call probe ring)"
tab
note allow_focus "$(call probe focused) $(call probe ring)"
backtab
keys -k Return
for _ in $(seq 1 40); do [[ "$(lines "$WORK/requests.jsonl")" -ge 2 ]] && break; sleep 0.25; done
sleep 1.5
note reject_enter "$(call probe pending) $(lines "$WORK/requests.jsonl") $(call probe focused) $(call probe ring)"
note pend2 "$(call probe pend)"
sleep 1.5
keys -k Escape
newest=$(( $(call probe messages) - 1 ))
tab_to "message:$newest" 6
card="$(call probe pendingIndex)"
for _ in $(seq $(( card + 1 )) "$newest"); do keys -k Up; done
note card2 "$card $(call probe focused)"
tab_to Reject 6
keys -k space
for _ in $(seq 1 40); do [[ "$(lines "$WORK/requests.jsonl")" -ge 3 ]] && break; sleep 0.25; done
sleep 1.5
note reject_space "$(call probe pending) $(lines "$WORK/requests.jsonl")"

# a message deleted by key hands the keys to the one now in its place
keys -k Escape
before="$(call probe messages)"
# Tab enters the conversation on the message in view; Up walks back from there, and stops at the first one
to_message
for _ in $(seq 1 "$before"); do keys -k Up; done
note first_message "$(call probe focused)"
tab_to "Delete message" 12
note delete_focus "$(call probe focused)"
keys -k Return
sleep 1
note delete "$(( before - $(call probe messages) )) $(call probe focused) $(call probe ring)"

# Scroll to Bottom: Tab reaches it after the conversation while the reader is scrolled up; Enter, then Space, go to
# the end and leave the keys on the newest message
note fill "$(call probe fill 4)"
sleep 1
for press in Return space; do
    keys -k Escape
    to_message
    for _ in $(seq 1 "$(call probe messages)"); do keys -k Up; done
    note "scroll_up_$press" "$(call probe atEnd)"
    tab_to scrollToBottom 12
    note "scroll_focus_$press" "$(call probe focused) $(call probe ring)"
    keys -k "$press"
    sleep 1
    note "scroll_$press" "$(call probe atEnd) $(call probe focused) newest=message:$(( $(call probe messages) - 1 ))"
done

# a rail icon answers Enter; New chat answers Space
keys -k Escape
backtab
backtab
backtab
backtab
backtab
backtab
note rail_focus "$(call probe focused) $(call probe ring)"
keys -k Return
sleep 1
note rail_enter "$(call probe state)"
keys -M ctrl -k 1 -m ctrl
sleep 1
note back_on_chat "$(call probe state) $(call probe focused)"

# the model picker: Down past the last model reaches Add a provider; Enter, then Space, on it open Settings on AI
downs() { local args=() _; for _ in $(seq 1 "$1"); do args+=(-k Down); done; wtype -d 120 -k Shift_R "${args[@]}"; sleep 0.8; }
for press in Return space; do
    tab_to routeModel 6
    keys -k Return
    sleep 0.5
    note "picker_open_$press" "$(call probe picker) $(call probe focused)"
    downs "$(( $(call probe picker | cut -d' ' -f3) + 1 ))"
    note "picker_add_$press" "$(call probe focused) $(call probe ring) $(call probe picker)"
    if [[ $press == Return ]]; then
        keys -k Down
        note picker_add_stays "$(call probe focused) $(call probe picker)"
        keys -k Up
        note picker_up "$(call probe focused) $(call probe picker)"
        keys -k Down
    fi
    keys -k "$press"
    sleep 1
    note "picker_$press" "$(call probe picker) $(paste -sd' ' "$WORK/settings-opened" 2> /dev/null)"
done
keys -M ctrl -k 1 -m ctrl
sleep 1

# the same ring in the light palette
call probe light "$(jq -c '.light | del(.source_color)' "$REPO_ROOT/dots/.config/quickshell/koompi/scripts/colors/palette.json")"
sleep 1.5
backtab
note light_close "$(call probe focused) $(call probe ring)"
tab
tab
tab
note light_model "$(call probe focused) $(call probe ring)"
backtab
backtab
backtab
backtab
note light_new_chat "$(call probe focused)"
keys -k space
sleep 1
note new_chat "$(call probe messages) $(call probe state)"

# Escape outside the conversation closes the window
keys -k Escape
note escape_closes "$(call probe state)"

# with KA_SHOTS=<dir>, crops of the nested output round Add a provider with the keys, light then dark
if [[ -n ${KA_SHOTS:-} ]] && command -v grim > /dev/null 2>&1; then
    mkdir -p "$KA_SHOTS"
    for scheme in light dark; do
        if [[ $scheme == dark ]]; then
            call probe light "$(jq -c '.dark | del(.source_color)' "$REPO_ROOT/dots/.config/quickshell/koompi/scripts/colors/palette.json")"
            sleep 1.5
        fi
        call intelligence open > /dev/null
        sleep 1.5
        tab_to routeModel 8
        keys -k Return
        sleep 0.5
        downs "$(( $(call probe picker | cut -d' ' -f3) + 1 ))"
        read -r x y w h < <(call probe rect)
        y=$(( y - 200 < 0 ? 0 : y - 200 ))
        grim -g "$(( x - 24 )),$y $(( w + 48 ))x$(( h + 224 ))" "$KA_SHOTS/picker-add-$scheme.png" 2>> "$WORK/grim.err"
        keys -k Escape
        call intelligence close > /dev/null
        sleep 1
    done
fi

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 400 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2; }
# $1 reading, $2 an extended regex it must match, $3 what it proves
expect() { [[ "$(reading "$1")" =~ $2 ]] || bad "$3: $1 read '$(reading "$1")'"; }
# one ring on the focused item, shown, in the card's text colour, 3:1 or more on what is under it
ring() {
    local r
    r="$(reading "$1")"
    if [[ $r =~ rings=1\ shown=true\ colour=(#[0-9a-f]{6})\ want=(#[0-9a-f]{6})\ surface=([0-9.]+) ]] && [[ ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        && awk -v s="${BASH_REMATCH[3]}" 'BEGIN { exit !(s >= 3) }'; then
        return 0
    fi
    bad "$2 wears the ring in the card's text colour: $1 read '$r'"
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
[[ "$(reading model)" == fixture-llm ]] || { dump; fail "setup: the fixture model is not the assistant's model: '$(reading model)'"; }
expect open '^true 0 composer$' "setup: the window opens on Chat with the keys in the composer"

RAIL="railToggle,rail:Chat,rail:Threads,rail:Memory,rail:Activity,rail:Active Context,newChatButton,closeButton"
EMPTY="send,attach,routeModel,starter,starter,starter,$RAIL,composer"
rev() { tr ',' '\n' <<< "$1" | tac | paste -sd, -; }
expect empty_forward "^${EMPTY}$" "an empty chat: Tab walks composer, send, attach, the model, the starters, the rail, New chat, Close and back"
expect empty_back "^$(rev "${EMPTY%,composer}"),composer$" "an empty chat: Shift+Tab walks the same loop backwards"
expect empty_text '^"hello"$' "Tab and Shift+Tab type nothing into the composer"
expect backtab_from_composer '^closeButton "hello"$' "Shift+Tab from the composer goes to Close and types no tab"
expect tab_home '^composer$' "Tab from Close comes round to the composer"
expect send_focus '^send ' "Tab from the composer reaches send"
ring send_focus "send"
expect shift_enter '^"hello\\nx" 0$' "Shift+Enter makes a new line and sends nothing"
expect sent '^1 2 ""$' "Enter in the composer sends"
CONVO="attach,routeModel,message:1,Copy code,Save code to Downloads,Regenerate response,This is wrong,Copy message,Edit message,View Markdown source,Delete message,$RAIL,composer"
expect convo_forward "^${CONVO}$" "with a conversation: Tab walks composer, attach, the model, the conversation and its newest message's controls, the rail, New chat, Close and back"
expect convo_back "^$(rev "${CONVO%,composer}"),composer$" "with a conversation: Shift+Tab walks the same loop backwards"
expect message_focus '^message:1 .* 1 shown=true$' "the conversation's stop is its newest message"
ring message_focus "the message with the keys"
expect up '^message:0 0 shown=true ' "Up moves to the message before, on screen"
ring up "the message Up moved to"
expect down '^message:1 1 shown=true$' "Down moves back"
expect copy_focus '^Copy code ' "Tab goes on into the message's code block: Copy"
ring copy_focus "a code block's Copy"
expect copy_enter '^true Copy code$' "Enter on Copy copies the code"
expect copy_reset '^false$' "setup: Copy's mark goes out"
expect copy_space '^true Copy code$' "Space on Copy copies the code"
expect code_click '^code-text$' "setup: a click leaves the keys in a code block"
expect code_tab '^Regenerate response same$' "Tab passes a code block on and types nothing into it"
expect code_backtab '^Save code to Downloads same$' "Shift+Tab passes a code block on"
expect code_ctrl_tab '^true 1$' "Ctrl+Tab from a code block changes pane"
expect code_after '^same$' "Ctrl+Tab types nothing into a code block"
expect answer_click '^answer-text$' "setup: a click leaves the keys in an answer's words"
expect answer_tab '^[A-Z][A-Za-z ]+ same$' "Tab passes an answer's words on to a control"
expect pend '^true$' "setup: a message waits for a decision"
expect composer_again '^composer$' "Escape in the conversation goes back to the composer"
expect card_message '^message:2 2 shown=true$' "the conversation's stop is the message waiting for a decision"
expect card_first '^Allowed rules$' "Tab goes on into the approval card"
expect reject_focus '^Reject ' "Tab reaches Reject"
ring reject_focus "Reject"
expect allow_focus '^(Always allow|Allow once) ' "Tab reaches Allow"
ring allow_focus "Allow"
expect reject_enter '^false 2 message:2 ' "Enter on Reject answers the card, the turn goes on and the keys stay on its message"
ring reject_enter "the message whose card was answered"
expect pend2 '^true$' "setup: a second message waits for a decision"
[[ "$(reading card2)" =~ ^([0-9]+)\ message:([0-9]+)$ && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
    || bad "Up from the newest message reaches the one waiting for a decision: card2 read '$(reading card2)'"
expect reject_space '^false 3$' "Space on Reject answers the card"
expect first_message '^message:0$' "Up walks back to the first message"
expect delete_focus '^Delete message$' "Tab reaches a message's Delete"
expect delete '^1 message:0 ' "a message deleted by key hands the keys to the one in its place"
ring delete "the message that took the keys"
expect fill '^[0-9]+$' "setup: long answers fill the conversation"
for press in Return space; do
    expect "scroll_up_$press" '^false true$' "setup: Up to the first message scrolls the conversation up ($press)"
    expect "scroll_focus_$press" '^scrollToBottom ' "Tab after the conversation reaches Scroll to Bottom ($press)"
    ring "scroll_focus_$press" "Scroll to Bottom ($press)"
    [[ "$(reading "scroll_$press")" =~ ^true\ false\ (message:[0-9]+)\ newest=(message:[0-9]+)$ && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        || bad "$press on Scroll to Bottom goes to the end, keys on the newest message: scroll_$press read '$(reading "scroll_$press")'"
done
expect rail_focus '^rail:Threads ' "Shift+Tab from the composer walks Close, New chat, then the rail"
ring rail_focus "a rail icon"
expect rail_enter '^true 1$' "Enter on a rail icon opens its pane"
expect back_on_chat '^true 0 composer$' "Ctrl+1 is back on Chat with the keys in the composer"
for press in Return space; do
    expect "picker_open_$press" '^true [0-9]+ [1-9][0-9]* ModelPicker$' "setup: Enter on the model opens the picker with the keys in it ($press)"
    [[ "$(reading "picker_add_$press")" =~ ^addProvider\ .*\ true\ ([0-9]+)\ ([0-9]+)$ && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        || bad "Down past the last model puts the keys on Add a provider, the list's highlight off its rows ($press): picker_add_$press read '$(reading "picker_add_$press")'"
    ring "picker_add_$press" "Add a provider ($press)"
done
[[ "$(reading picker_add_stays)" =~ ^addProvider\ true\ ([0-9]+)\ ([0-9]+)$ && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
    || bad "Down on Add a provider stays there: picker_add_stays read '$(reading picker_add_stays)'"
[[ "$(reading picker_up)" =~ ^ModelPicker\ true\ ([0-9]+)\ ([0-9]+)$ && $(( BASH_REMATCH[1] + 1 )) == "${BASH_REMATCH[2]}" ]] \
    || bad "Up from Add a provider gives the keys back to the list, on the last model: picker_up read '$(reading picker_up)'"
expect picker_Return '^false [-0-9]+ [0-9]+ ai$' "Enter on Add a provider opens Settings on AI once and closes the picker"
expect picker_space '^false [-0-9]+ [0-9]+ ai ai$' "Space on Add a provider opens Settings on AI once more and closes the picker"
expect light_close '^closeButton ' "light: Shift+Tab reaches Close"
ring light_close "light: Close"
expect light_model '^routeModel ' "light: Tab reaches the model"
ring light_model "light: the model"
expect light_new_chat '^newChatButton$' "setup: the keys on New chat"
expect new_chat '^0 true 0$' "Space on New chat starts a new chat"
expect escape_closes '^false 0$' "Escape outside the conversation closes the window"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain" | grep -E 'aiChat|intelligence|probe' | head -5)"
[[ -z "$errors" ]] || bad "the window logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   assistant window by keyboard: one Tab loop both ways, Enter and Shift+Enter in the composer, the conversation one stop with Up and Down, code blocks and answers pass Tab, Copy, Reject, a rail icon and New chat answer Enter or Space, a deleted message hands the keys on, Scroll to Bottom answers Enter and Space, the model picker's Add a provider by Down, Enter and Space, the ring dark and light, Escape"
echo "     Tab, empty chat: composer,$EMPTY"
echo "     Tab, with a conversation: composer,$CONVO"
