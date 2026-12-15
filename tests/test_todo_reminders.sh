#!/usr/bin/env bash
# The to-do list's reminders (shell-services/todo, `koompi-todo check`, the pass koompi-todo.service runs every 20 s).
# On a private bus, a stand-in notification server and logind (tests/todo-notify-standin.py) take the notices; the
# clock is pinned with KOOMPI_TODO_NOW. It reads back: a timed task due raises one notice, high priority as critical,
# kept until seen, a click opening the island's to-do; it is said once; nothing is said while the session is locked and
# it comes after the unlock; the brief of the day comes once, from 08:00, never before; a day with no time raises no
# notice of its own; and the CLI reads a line, ticks a repeat forward and keeps the shell's old file. Also the unit.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
UNIT="$REPO_ROOT/dots/.config/systemd/user/koompi-todo.service"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -qx 'ExecStart=%h/.local/bin/koompi-todo daemon' "$UNIT" || fail "koompi-todo.service does not run the daemon"
grep -qx 'WantedBy=graphical-session.target' "$UNIT" || fail "koompi-todo.service is not started with the session"
grep -q 'systemctl --user enable koompi-todo' "$REPO_ROOT/sdata/install/setups/system.sh" || fail "setup never enables koompi-todo"
# restarted, so an update's new binary is the one running
grep -q 'systemctl --user restart koompi-todo' "$REPO_ROOT/sdata/install/setups/system.sh" || fail "setup leaves an old koompi-todo daemon running"
grep -q -- '-p koompi-todo' "$REPO_ROOT/sdata/install/setups/system.sh" || fail "setup never builds koompi-todo"
echo "ok   static: the unit runs the daemon with the session, and setup builds and enables it"

for tool in cargo dbus-run-session jq python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, static checks only"; exit 0; }

TARGET="${XDG_CACHE_HOME:-$HOME/.cache}/koompi/test-build/shell-services"
(cd "$REPO_ROOT/shell-services" && cargo build --quiet --locked -p koompi-todo --target-dir "$TARGET") || fail "koompi-todo did not build"
BIN="$TARGET/debug/koompi-todo"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp "$REPO_ROOT/tests/todo-notify-standin.py" "$WORK/"

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
python3 -I "$WORK/todo-notify-standin.py" "$WORK/sent.log" "$WORK/locked" > "$WORK/standin.out" 2>&1 &
for _ in $(seq 1 50); do grep -q ready "$WORK/standin.out" 2> /dev/null && break; sleep 0.1; done
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
sent() { grep -c . "$WORK/sent.log" 2> /dev/null || echo 0; }
last() { tail -n 1 "$WORK/sent.log" | jq -r "$1"; }
at() { KOOMPI_TODO_NOW="$1" "$BIN" "${@:2}"; }

# the shell's own file, as it is before koompi-todo: no ids, no dates
echo '[{"content":"Old task","done":false}]' > "$KOOMPI_TODO_FILE"
at 2026-12-15T07:00 add Pay rent today 9:30am '!!' > /dev/null
at 2026-12-15T07:00 add Renew the domain today > /dev/null
check "a line is read for its day, time and priority" "$(jq -c '.[1] | [.content, .due, .priority]' "$KOOMPI_TODO_FILE")" '["Pay rent","2026-12-15T09:30",1]'
check "the old task is kept, and given an id" "$(jq -r '.[0] | "\(.content) \(.id | length > 0)"' "$KOOMPI_TODO_FILE")" "Old task true"

at 2026-12-15T07:00 check
check "before 08:00 and before 09:30, nothing is said" "$(sent)" 0

touch "$WORK/locked"
at 2026-12-15T10:00 check
check "locked, the due task waits" "$(sent)" 0
rm "$WORK/locked"

at 2026-12-15T10:00 check
check "unlocked, one notice and one brief" "$(sent)" 2
first="$(head -n 1 "$WORK/sent.log")"
check "the notice names the task and its time" "$(jq -r '"\(.app)|\(.summary)|\(.body)"' <<< "$first")" "To-do|Pay rent|Due at 09:30"
check "high priority is critical and stays until seen" "$(jq -r '"\(.hints.urgency) \(.timeout)"' <<< "$first")" "2 0"
check "a click opens the island's to-do" "$(jq -r '.hints["koompi-exec-argv"]' <<< "$first" | jq -r 'join(" ")')" "qs -c koompi ipc call island pageWith day todo"
check "the brief counts the day's tasks, the one past its time as overdue" "$(last .summary)" "2 tasks for today · 1 overdue"
check "and lists them, timed first" "$(last .body)" $'09:30 Pay rent\nRenew the domain'

at 2026-12-15T10:20 check
check "said once: no second notice, no second brief" "$(sent)" 2

at 2026-12-16T07:30 check
check "the next morning before 08:00: nothing" "$(sent)" 2
at 2026-12-16T08:00 check
check "from 08:00 the overdue ones are in the brief" "$(last .summary)" "2 tasks for today · 2 overdue"

id="$(at 2026-12-16T09:00 add standup every weekday 9am | cut -d' ' -f1)"
at 2026-12-18T09:05 done "$id" > /dev/null
check "ticking a weekday repeat on Friday brings it back on Monday" "$(jq -r '[.[] | select(.content == "standup" and .done == false)][0].due' "$KOOMPI_TODO_FILE")" "2026-12-21T09:00"
mcp="$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
    '{"jsonrpc":"2.0","method":"notifications/initialized"}' '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"todo","arguments":{"op":"add","line":"call Dara fri 5pm p1"}}}' \
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"todo","arguments":{"op":"rm","id":"x"}}}' | at 2026-12-16T09:00 mcp)"
check "mcp: one todo tool, with no delete" "$(jq -rs '.[1].result.tools | map(.name + ":" + (.inputSchema.properties.op.enum | join(","))) | join(" ")' <<< "$mcp")" "todo:list,add,done,undone,postpone"
check "mcp: add reads the line like the island" "$(jq -rs '.[2].result.content[0].text' <<< "$mcp" | sed 's/^Added: [^ ]* · //')" "call Dara · 2026-12-18 17:00 · high"
check "mcp: anything else is refused" "$(jq -rs '.[3].result.isError' <<< "$mcp")" true

# a task another program wrote with no id, and words that look like markup: said once, shown as written
before="$(sent)"
jq -c '. + [{"content":"Fix <b>bold</b> & co","due":"2026-12-16T09:30"},{"content":"Mail Dara","due":"2026-12-16T09:30"}]' "$KOOMPI_TODO_FILE" > "$WORK/next.json"
mv "$WORK/next.json" "$KOOMPI_TODO_FILE"
at 2026-12-16T10:00 check
at 2026-12-16T10:00 check
check "a task with no id is said once" "$(( $(sent) - before ))" 1
check "its words are markup-escaped in the body" "$(last .body)" $'Fix &lt;b&gt;bold&lt;/b&gt; &amp; co\nMail Dara'
check "and the list is still whole, every task with an id" "$(jq -r '[.[] | select((.id // "") == "")] | length' "$KOOMPI_TODO_FILE")" 0
check "no write leaves a file beside the list" "$(find "$(dirname "$KOOMPI_TODO_FILE")" -maxdepth 1 -name 'todo.json.*' ! -name 'todo.json.lock' | wc -l)" 0

# --json before the command asks for JSON; after it, it is a word of the task
check "--json after the command is part of the task" "$(at 2026-12-16T10:00 add read the --json docs | cut -d' ' -f2-)" "read the --json docs"
check "an empty line adds nothing" "$(at 2026-12-16T10:00 add '  ' 2>&1; echo "rc=$?")" $'koompi-todo: a task needs some words\nrc=1'

# serve, as the shell talks to it
replies="$(printf '%s\n' '{"op":"add","args":["serve test tomorrow"],"tag":1}' '{"op":"daemon","args":[],"tag":2}' 'not json' \
    '{"op":"done","args":["nope"],"tag":4}' '{"op":"list","args":[],"tag":5}' | at 2026-12-16T10:00 serve)"
check "serve: add answers with the task and its id" "$(jq -rs '.[0] | "\(.tag) \(.ok) \(.out.content) \(.out.id | length > 0)"' <<< "$replies")" "1 true serve test true"
check "serve: a long-running op is refused" "$(jq -rs '.[1] | "\(.tag) \(.ok)"' <<< "$replies")" "2 false"
check "serve: a line that is not JSON is answered, not fatal" "$(jq -rs '.[2].ok' <<< "$replies")" false
check "serve: a missing id is said as such" "$(jq -rs '.[3].error' <<< "$replies")" "no task with id nope"
check "serve: still answering after all that" "$(jq -rs '.[4] | "\(.tag) \(.ok)"' <<< "$replies")" "5 true"

sid="$(jq -r '.[] | select(.content == "serve test") | .id' "$KOOMPI_TODO_FILE")"
undo="$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"todo","arguments":{"op":"done","id":"'"$sid"'"}}}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"todo","arguments":{"op":"undone","id":"'"$sid"'"}}}' | at 2026-12-16T10:00 mcp)"
check "mcp: a tick taken back is open again" "$(jq -rs '.[1].result.content[0].text' <<< "$undo" | cut -d: -f1) $(jq -r '.[] | select(.content == "serve test") | .done' "$KOOMPI_TODO_FILE")" "Open again false"
echo DONE
SH
chmod +x "$WORK/inner.sh"

out="$(WORK="$WORK" BIN="$BIN" KOOMPI_TODO_FILE="$WORK/todo.json" XDG_STATE_HOME="$WORK/state" \
    timeout 60 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- "$WORK/inner.sh" 2>&1)"
grep -E '^(PASS|FAIL) ' <<< "$out"
grep -qx DONE <<< "$out" || { printf '%s\n' "$out" | tail -20 >&2; cat "$WORK/standin.out" >&2; fail "the run did not finish"; }
grep -q '^FAIL ' <<< "$out" && fail "the reminders did not behave as shell-services/todo says"
echo "ok   todo reminders: due once, held while locked, the morning brief from 08:00 once, critical for high, a click opens the list, repeats tick forward"
