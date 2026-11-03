#!/usr/bin/env bash
# koompi-session keeps the desktop up (dots/.local/bin/koompi-session), against a fake
# Hyprland that speaks start-hyprland's watchdog protocol:
#   crash        a crash restarts the KOOMPI desktop, not Hyprland's safe mode (whose Super+M
#                exits the session); a crash under the lock restarts locked, handing the lock
#                to the shell; three crashes in ten minutes fall back to safe mode, five end it
#   clean        "end" and an exit end the session; dying before "vax" is not restarted
#   signals      Hyprland runs in a session of its own, with no controlling tty and default
#                SIGINT/SIGQUIT; SIGINT and SIGHUP to the launcher are logged and ignored,
#                SIGTERM stops Hyprland cleanly, SIGKILL takes Hyprland with it
#   log          every start and how Hyprland ended goes to a log per session; realtime is off
#   relock       --relock hands the lock to the shell's quickshell:lock once it is registered
#   fallback     KOOMPI_SESSION_WATCHDOG=0 execs start-hyprland as before
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SESSION="$REPO_ROOT/dots/.local/bin/koompi-session"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
for tool in setsid setpriv mkfifo; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done
env --default-signal=INT true 2> /dev/null || { echo "skip: env has no --default-signal"; exit 0; }

WORK="$(mktemp -d)" || exit 1
trap '[[ -n "${KEEP:-}" ]] || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin" "$WORK/run" && chmod 700 "$WORK/run"

# Each start takes the next line of $PLAN and logs its arguments, session, tty and env.
cat > "$WORK/bin/Hyprland" << 'SH'
#!/usr/bin/env bash
fd=
args=("$@")
while (($#)); do [[ $1 == --watchdog-fd ]] && fd=$2; shift; done
n=$(($(cat "$STARTS" 2> /dev/null | wc -l) + 1))
printf '%s\n' "${args[*]}" >> "$STARTS"
step=$(sed -n "${n}p" "$PLAN")
{
    echo "pid $$"
    echo "sid $(ps -o sid= -p $$ | tr -d ' ')"
    echo "tty $(ps -o tty= -p $$ | tr -d ' ')"
    echo "sigign $(grep SigIgn /proc/self/status | awk "{ print \$2 }")"
    echo "no_rt ${HYPRLAND_NO_RT:-unset}"
} > "$WORK_DIR/start-$n"
case "$step" in
    clean) echo vax >&"$fd"; echo end >&"$fd"; exit 0 ;;
    crash) echo vax >&"$fd"; kill -KILL $$ ;;
    crash-locked) echo vax >&"$fd"; echo lock >&"$fd"; kill -KILL $$ ;;
    noinit) exit 1 ;;
    wait)
        trap 'echo end >&"$fd"; exit 0' TERM
        echo vax >&"$fd"
        for _ in $(seq 1 300); do sleep 0.1; done
        exit 0 ;;
esac
exit 0
SH
cat > "$WORK/bin/start-hyprland" << 'SH'
#!/usr/bin/env bash
echo "legacy $*" > "$WORK_DIR/legacy"
SH
chmod +x "$WORK/bin/"*

# $1 = case name, rest = plan steps; runs the session to its end (or 60 s)
run() {
    local name=$1
    shift
    mkdir -p "$WORK/$name/state"
    printf '%s\n' "$@" > "$WORK/$name/plan"
    env -u HYPRLAND_NO_RT -u KOOMPI_HYPRLAND_RT PATH="$WORK/bin:$PATH" KOOMPI_HYPRLAND_BIN="$WORK/bin/Hyprland" \
        KOOMPI_HYPRLAND_LAUNCHER="$WORK/bin/start-hyprland" XDG_RUNTIME_DIR="$WORK/run" \
        XDG_STATE_HOME="$WORK/$name/state" HOME="$WORK/$name" WORK_DIR="$WORK/$name" \
        PLAN="$WORK/$name/plan" STARTS="$WORK/$name/starts" \
        timeout 60 bash "$SESSION" < /dev/null > /dev/null 2>&1
    echo $? > "$WORK/$name/rc"
}
rc() { cat "$WORK/$1/rc"; }
starts() { cat "$WORK/$1/starts" 2> /dev/null; }
start_line() { sed -n "$2p" "$WORK/$1/starts" 2> /dev/null; }
log_of() { cat "$WORK/$1"/state/koompi/sessions/session-*.log 2> /dev/null; }

run crash crash clean
[[ $(rc crash) == 0 ]] || fail "a crash then a clean exit did not end the session with 0 (rc $(rc crash))"
[[ $(starts crash | wc -l) == 2 ]] || fail "a crash was not restarted once: $(starts crash | tr '\n' '|')"
grep -q -- --safe-mode <<< "$(start_line crash 2)" && fail "one crash restarted into safe mode, whose Super+M logs out"
grep -q "killed by SIGKILL" <<< "$(log_of crash)" || fail "the session log does not say Hyprland was killed by SIGKILL"
grep -q "restarting Hyprland" <<< "$(log_of crash)" || fail "the session log does not record the restart"
grep -q "no_rt 1" "$WORK/crash/start-1" || fail "Hyprland started with realtime on (HYPRLAND_NO_RT not set)"
(( failed )) || echo "ok   crash: one crash restarts the KOOMPI desktop, logged, realtime off"

run locked crash-locked clean
grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line locked 2)" \
    || fail "a crash under the lock did not restart locked with the relock command: $(start_line locked 2)"
grep -q -- --locked <<< "$(start_line locked 1)" && fail "the first start was locked"

run loop crash crash crash clean
grep -q -- --safe-mode <<< "$(start_line loop 4)" || fail "a third crash in ten minutes did not fall back to safe mode: $(start_line loop 4)"
grep -q -- --safe-mode <<< "$(start_line loop 3)" && fail "the second crash already went to safe mode"

run give-up crash crash crash crash crash clean
[[ $(rc give-up) == 1 && $(starts give-up | wc -l) == 5 ]] \
    || fail "five crashes in ten minutes did not end the session (rc $(rc give-up), $(starts give-up | wc -l) starts)"

run noinit noinit clean
[[ $(rc noinit) == 1 && $(starts noinit | wc -l) == 1 ]] || fail "a Hyprland that never came up was restarted, or the session ended 0"
(( failed )) || echo "ok   restarts: locked under the lock, safe mode on a crash loop, ends after five and when Hyprland never comes up"

# signals: the launcher and Hyprland live in different sessions
mkdir -p "$WORK/sig/state"
echo wait > "$WORK/sig/plan"
env -u HYPRLAND_NO_RT PATH="$WORK/bin:$PATH" KOOMPI_HYPRLAND_BIN="$WORK/bin/Hyprland" XDG_RUNTIME_DIR="$WORK/run" \
    XDG_STATE_HOME="$WORK/sig/state" HOME="$WORK/sig" WORK_DIR="$WORK/sig" PLAN="$WORK/sig/plan" STARTS="$WORK/sig/starts" \
    env --default-signal=INT,QUIT setsid bash "$SESSION" < /dev/null > /dev/null 2>&1 &
session=$!
for _ in $(seq 1 50); do [[ -s "$WORK/sig/start-1" ]] && break; sleep 0.1; done
hl=$(awk '/^pid/ { print $2 }' "$WORK/sig/start-1" 2> /dev/null)
[[ -n "$hl" ]] || fail "Hyprland never started under the signal test"
[[ $(awk '/^sid/ { print $2 }' "$WORK/sig/start-1") == "$hl" ]] || fail "Hyprland does not lead a session of its own"
[[ $(awk '/^tty/ { print $2 }' "$WORK/sig/start-1") == "?" ]] || fail "Hyprland has a controlling terminal"
ign=$((16#$(awk '/^sigign/ { print $2 }' "$WORK/sig/start-1")))
(( ign & 6 )) && fail "Hyprland starts with SIGINT or SIGQUIT ignored, and so would every app it launches"
sleep 1.5
kill -INT "$session"; kill -HUP "$session"
sleep 1.5
kill -0 "$hl" 2> /dev/null || fail "SIGINT or SIGHUP to the launcher took Hyprland down"
kill -0 "$session" 2> /dev/null || fail "SIGINT or SIGHUP ended the launcher"
kill -TERM "$session"
for _ in $(seq 1 50); do kill -0 "$session" 2> /dev/null || break; sleep 0.1; done
kill -0 "$session" 2> /dev/null && fail "SIGTERM did not end the session"
wait "$session"
[[ $? == 0 ]] || fail "a SIGTERM stop did not end the session with 0"
kill -0 "$hl" 2> /dev/null && fail "SIGTERM left Hyprland running"
grep -q "got SIGINT, ignored" <<< "$(log_of sig)" || fail "the ignored SIGINT is not in the session log"
grep -q "exited with status 0 (up: 1, clean exit: 1" <<< "$(log_of sig)" || fail "the SIGTERM stop is not logged as a clean exit: $(log_of sig | tail -2)"

# SIGKILL to the launcher takes Hyprland with it
mkdir -p "$WORK/kill/state"
echo wait > "$WORK/kill/plan"
env PATH="$WORK/bin:$PATH" KOOMPI_HYPRLAND_BIN="$WORK/bin/Hyprland" XDG_RUNTIME_DIR="$WORK/run" XDG_STATE_HOME="$WORK/kill/state" \
    HOME="$WORK/kill" WORK_DIR="$WORK/kill" PLAN="$WORK/kill/plan" STARTS="$WORK/kill/starts" \
    env --default-signal=INT,QUIT setsid bash "$SESSION" < /dev/null > /dev/null 2>&1 &
session=$!
for _ in $(seq 1 50); do [[ -s "$WORK/kill/start-1" ]] && break; sleep 0.1; done
hl=$(awk '/^pid/ { print $2 }' "$WORK/kill/start-1" 2> /dev/null)
kill -KILL "$session"
wait "$session" 2> /dev/null
for _ in $(seq 1 30); do kill -0 "${hl:-999999999}" 2> /dev/null || break; sleep 0.1; done
kill -0 "${hl:-999999999}" 2> /dev/null && { fail "Hyprland outlived a SIGKILLed launcher"; kill -KILL "$hl"; }
(( failed )) || echo "ok   signals: own session, no tty, default SIGINT; INT/HUP ignored and logged, TERM stops it cleanly, KILL takes it along"

# relock: waits for the shell's lock shortcut, then dispatches it
cat > "$WORK/bin/hyprctl" << 'SH'
#!/usr/bin/env bash
case $1 in
    globalshortcuts) [[ -e "$WORK_DIR/registered" ]] && echo "quickshell:lock -> Locks the screen" ;;
    dispatch) echo "$2" >> "$WORK_DIR/dispatched" ;;
esac
exit 0
SH
chmod +x "$WORK/bin/hyprctl"
mkdir -p "$WORK/relock"
( sleep 1; : > "$WORK/relock/registered" ) &
env PATH="$WORK/bin:$PATH" WORK_DIR="$WORK/relock" timeout 20 bash "$SESSION" --relock
[[ $? == 0 ]] || fail "--relock did not finish once the shell registered its lock"
grep -qx 'hl.dsp.global("quickshell:lock")' "$WORK/relock/dispatched" 2> /dev/null || fail "--relock did not dispatch quickshell:lock"

# fallback
mkdir -p "$WORK/legacy"
env PATH="$WORK/bin:$PATH" KOOMPI_SESSION_WATCHDOG=0 KOOMPI_HYPRLAND_LAUNCHER="$WORK/bin/start-hyprland" WORK_DIR="$WORK/legacy" \
    timeout 10 bash "$SESSION"
grep -q "^legacy" "$WORK/legacy/legacy" 2> /dev/null || fail "KOOMPI_SESSION_WATCHDOG=0 did not exec start-hyprland"
(( failed )) || echo "ok   relock hands the lock to the shell; the watchdog can be turned off"
exit $failed
