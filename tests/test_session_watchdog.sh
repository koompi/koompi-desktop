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
#   another one  a compositor that KOOMPI_HYPRLAND_BIN names makes way for the Hyprland on PATH
#                when it is missing, dies twice before "vax", hangs before it, or crashes three
#                times in ten minutes; no safe mode, a fresh crash count, a held lock stays held
#   a trial      ~/.local/state/koompi/other-compositor-once names one for a single login. It makes
#                way at its first crash, when nobody says yes in time, on "Go back" and when it stops
#                answering, each with its reason in the log; the time stands while the screen is
#                locked, and a mark that can't be removed starts nothing but the default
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
before=$(awk '/^pid/ { print $2 }' "$WORK_DIR/start-$((n - 1))" 2> /dev/null)
{
    [[ -n $before ]] && kill -0 "$before" 2> /dev/null && echo "beside $before"
    echo "exe $0"
    echo "pid $$"
    echo "sid $(ps -o sid= -p $$ | tr -d ' ')"
    echo "tty $(ps -o tty= -p $$ | tr -d ' ')"
    echo "sigign $(grep SigIgn /proc/self/status | awk "{ print \$2 }")"
    echo "no_rt ${HYPRLAND_NO_RT:-unset}"
    echo "trial ${KOOMPI_TRIAL:-unset}"
} > "$WORK_DIR/start-$n"
up() { trap 'echo end >&"$fd"; exit 0' TERM; echo vax >&"$fd"; }
say() { [[ -z "${KOOMPI_TRIAL:-}" ]] || echo "$1" > "$KOOMPI_TRIAL.answer"; }
naps() { for _ in $(seq 1 "$1"); do sleep 0.1; done; }
# the lock file by which hyprctl finds an instance, and the shell that hyprctl of ours looks for
instance() { mkdir -p "$XDG_RUNTIME_DIR/hypr/fake-$$"; printf '%s\nwayland-9\n' $$ > "$XDG_RUNTIME_DIR/hypr/fake-$$/hyprland.lock"; }
case "$step" in
    asked) up; say asked; naps 300 ;;
    asked-once) up; say asked; naps 60; echo end >&"$fd"; exit 0 ;;
    keep) up; say keep; naps 60; cp "$KOOMPI_TRIAL.left" "$WORK_DIR/left"; echo end >&"$fd"; exit 0 ;;
    keep-back) up; say keep; naps 50; say back; naps 300 ;;
    back) up; say back; naps 300 ;;
    locked-long)
        up; naps 15; echo lock >&"$fd"; naps 25; cp "$KOOMPI_TRIAL.left" "$WORK_DIR/left-1"; naps 35
        cp "$KOOMPI_TRIAL.left" "$WORK_DIR/left-2"; echo unlock >&"$fd"; naps 300 ;;
    freeze) instance; up; say keep; naps 50; date +%s > "$WORK_DIR/froze"; kill -STOP $$ ;;
    freeze-locked) instance; up; say keep; naps 20; echo lock >&"$fd"; naps 30; kill -STOP $$ ;;
    # it is slow for 4 s, the laptop sleeps for 7, and it is slow for 4 s more
    sleeps)
        instance; up; say keep; naps 40; launcher=$PPID
        (sleep 4; kill -STOP "$launcher"; sleep 7; kill -CONT "$launcher"; sleep 4; kill -CONT $$) & kill -STOP $$
        naps 60; echo end >&"$fd"; exit 0 ;;
    answers) instance; up; say keep; naps 120; echo end >&"$fd"; exit 0 ;;
    clean) echo vax >&"$fd"; echo end >&"$fd"; exit 0 ;;
    crash) echo vax >&"$fd"; kill -KILL $$ ;;
    crash-locked-halves)
        printf v >&"$fd"; sleep 1.5; echo ax >&"$fd"; printf lo >&"$fd"; sleep 1.5; echo ck >&"$fd"; kill -KILL $$ ;;
    crash-locked) echo vax >&"$fd"; echo lock >&"$fd"; kill -KILL $$ ;;
    noinit) exit 1 ;;
    hang) trap 'echo end >&"$fd"; exit 0' TERM; for _ in $(seq 1 300); do sleep 0.1; done ;;
    hang-stubborn) trap '' TERM; for _ in $(seq 1 300); do sleep 0.1; done ;;
    slow) sleep 5; echo vax >&"$fd"; echo end >&"$fd"; exit 0 ;;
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
# the services are test_session_services.sh's; none of the user's own are reached from here
printf '#!/bin/sh\nexit 1\n' > "$WORK/bin/systemctl"
# answers for an instance whose process runs, as the compositor's socket does
cat > "$WORK/bin/hyprctl" << 'SH'
#!/usr/bin/env bash
[[ $1 == -i && $3 == version ]] || exit 1
pid=$(head -1 "$XDG_RUNTIME_DIR/hypr/$2/hyprland.lock") || exit 1
echo "$2" >> "$WORK_DIR/asked"
while [[ $(ps -o stat= -p "$pid") == T* ]]; do sleep 0.1; done
SH
# CLICK=1: somebody clicks "Keep it" right after an answer was read, before it is deleted
printf '#!/bin/sh\ncase "$CLICK $*" in 1*.answer) echo keep > "$KOOMPI_TRIAL.answer" ;; esac\nexec %s "$@"\n' "$(command -v rm)" > "$WORK/bin/rm"
printf '#!/bin/sh\n%s "$@"\ncase "$CLICK $*" in 1*.answer*) CLICK= ; [ -e "$KOOMPI_TRIAL.clicked" ] || echo keep | tee "$KOOMPI_TRIAL.clicked" > "$KOOMPI_TRIAL.answer" ;; esac\n' "$(command -v mv)" > "$WORK/bin/mv"
chmod +x "$WORK/bin/"*
mkdir -p "$WORK/other"
cp "$WORK/bin/Hyprland" "$WORK/other/compositor"
install -m 644 "$WORK/bin/Hyprland" "$WORK/other/not-executable"

# $1 = case name, rest = plan steps; runs the session to its end (or 60 s)
run() {
    local name=$1
    shift
    mkdir -p "$WORK/$name/state"
    printf '%s\n' "$@" > "$WORK/$name/plan"
    env -u HYPRLAND_NO_RT -u KOOMPI_HYPRLAND_RT PATH="$WORK/bin:$PATH" KOOMPI_HYPRLAND_BIN="${BIN-$WORK/bin/Hyprland}" \
        KOOMPI_HYPRLAND_LAUNCHER="$WORK/bin/start-hyprland" XDG_RUNTIME_DIR="$WORK/run" \
        XDG_STATE_HOME="$WORK/$name/state" HOME="$WORK/$name" WORK_DIR="$WORK/$name" \
        PLAN="$WORK/$name/plan" STARTS="$WORK/$name/starts" KOOMPI_TEST_HANG_SECONDS="${HANG:-30}" \
        KOOMPI_TEST_TRIAL_SECONDS="${TRIAL:-90}" KOOMPI_TEST_FREEZE_SECONDS="${FREEZE:-15}" \
        timeout 60 bash "$SESSION" < /dev/null > /dev/null 2>&1
    echo $? > "$WORK/$name/rc"
}
rc() { cat "$WORK/$1/rc"; }
starts() { cat "$WORK/$1/starts" 2> /dev/null; }
start_line() { sed -n "$2p" "$WORK/$1/starts" 2> /dev/null; }
# which compositor each start was, one letter each: d the default, o the other one
who() {
    local i exe out=""
    for ((i = 1; i <= $(starts "$1" | wc -l); i++)); do
        exe=$(awk '/^exe/ { print $2 }' "$WORK/$1/start-$i")
        [[ $exe == "$WORK/other/"* ]] && out+=o || out+=d
    done
    echo "$out"
}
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

# each word comes in two halves, and the launcher's second runs out between them
run halves crash-locked-halves clean
grep -q -- "--locked --locked-cmd" <<< "$(start_line halves 2)" \
    || fail "a word that came in halves was lost, so the restart after a crash is not locked: $(starts halves | tr '\n' '|') $(log_of halves | grep "killed by")"

run loop crash crash crash clean
grep -q -- --safe-mode <<< "$(start_line loop 4)" || fail "a third crash in ten minutes did not fall back to safe mode: $(start_line loop 4)"
grep -q -- --safe-mode <<< "$(start_line loop 3)" && fail "the second crash already went to safe mode"

run give-up crash crash crash crash crash clean
[[ $(rc give-up) == 1 && $(starts give-up | wc -l) == 5 ]] \
    || fail "five crashes in ten minutes did not end the session (rc $(rc give-up), $(starts give-up | wc -l) starts)"

run noinit noinit clean
[[ $(rc noinit) == 1 && $(starts noinit | wc -l) == 1 ]] || fail "a Hyprland that never came up was restarted, or the session ended 0"
(( failed )) || echo "ok   restarts: locked under the lock, safe mode on a crash loop, ends after five and when Hyprland never comes up"

# another compositor, on trial; the cases mostly wait, so they run side by side
other() { BIN="$WORK/other/compositor" run "$@" & }
BIN="$WORK/other/nothing-here" run missing clean &
BIN="$WORK/other/not-executable" run no-x clean &
other early noinit noinit clean
other early-once noinit clean
other early-apart noinit crash noinit clean
other early-both noinit noinit noinit clean
# the default is slow too, in every one of these, and nobody ends it
HANG=3 other hang hang slow
HANG=3 other hang-stubborn hang-stubborn slow
HANG=3 other hang-locked crash-locked hang slow
HANG=3 run default-slow slow &
other other-loop crash crash crash clean
other count crash crash crash crash crash crash clean
other lock-loop crash crash crash-locked clean
other lock-early crash-locked noinit noinit clean
BIN='' run unset crash crash crash clean &
wait

[[ $(rc missing) == 0 && $(who missing) == d && ! -e "$WORK/missing/legacy" ]] \
    || fail "a missing compositor did not start the default at once (rc $(rc missing), starts '$(who missing)', legacy: $(cat "$WORK/missing/legacy" 2> /dev/null))"
grep -q "other/nothing-here is missing or not executable, starting Hyprland instead" <<< "$(log_of missing)" \
    || fail "the session log does not say why the default was started: $(log_of missing)"
[[ $(rc no-x) == 0 && $(who no-x) == d ]] || fail "a compositor that is not executable did not start the default (rc $(rc no-x), starts '$(who no-x)')"

[[ $(rc early) == 0 && $(who early) == ood ]] || fail "dying twice before vax did not give way to the default (rc $(rc early), starts '$(who early)')"
grep -q "other/compositor died twice before it was up, starting Hyprland instead" <<< "$(log_of early)" \
    || fail "the session log does not say that the other compositor never came up"
[[ $(rc early-once) == 0 && $(who early-once) == oo ]] \
    || fail "dying once before vax was not tried once more (rc $(rc early-once), starts '$(who early-once)')"
[[ $(who early-apart) == oooo ]] || fail "early deaths with a good start between them gave up the compositor: '$(who early-apart)'"
[[ $(rc early-both) == 1 && $(who early-both) == ood ]] \
    || fail "a default that never came up either did not end the session (rc $(rc early-both), starts '$(who early-both)')"

[[ $(rc hang) == 0 && $(who hang) == od ]] \
    || fail "a compositor that hangs did not give way to the default at once (rc $(rc hang), starts '$(who hang)')"
grep -q "other/compositor hung for 3 s before it was up, starting Hyprland instead" <<< "$(log_of hang)" \
    || fail "the session log does not say that the other compositor hung"
grep -q "killing it" <<< "$(log_of hang)" && fail "a compositor that obeys SIGTERM was killed"
[[ $(rc hang-stubborn) == 0 && $(who hang-stubborn) == od ]] \
    || fail "a hanging compositor that ignores SIGTERM did not give way (rc $(rc hang-stubborn), starts '$(who hang-stubborn)')"
grep -q "killed by SIGKILL" <<< "$(log_of hang-stubborn)" || fail "a hanging compositor that ignores SIGTERM was not killed"
[[ $(who hang-locked) == ood ]] && grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line hang-locked 3)" \
    || fail "a hang after a crash under the lock did not start the default locked ('$(who hang-locked)'): $(start_line hang-locked 3)"
grep -l '^beside' "$WORK"/hang*/start-* && fail "the default was started while the hanging compositor was still there"
[[ $(rc default-slow) == 0 && $(who default-slow) == d ]] || fail "a default that is slow to report was not waited for"
grep -q "hang\|hung" <<< "$(log_of default-slow)" && fail "the default is held to the time limit of another compositor"

[[ $(rc other-loop) == 0 && $(who other-loop) == oood ]] \
    || fail "three crashes did not give way to the default (rc $(rc other-loop), starts '$(who other-loop)')"
grep -q -- --safe-mode <<< "$(starts other-loop)" && fail "the default took over in safe mode: $(starts other-loop | tr '\n' '|')"
grep -q "other/compositor crashed three times in ten minutes, starting Hyprland instead" <<< "$(log_of other-loop)" \
    || fail "the session log does not say that the other compositor kept crashing"
[[ $(rc count) == 0 && $(who count) == ooodddd ]] || fail "the default did not start with a fresh crash count (rc $(rc count), starts '$(who count)')"
grep -q -- --safe-mode <<< "$(start_line count 6)" && fail "the default's second crash already went to safe mode"
grep -q -- --safe-mode <<< "$(start_line count 7)" || fail "the default's own third crash did not fall back to safe mode: $(start_line count 7)"

[[ $(who lock-loop) == oood ]] && grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line lock-loop 4)" \
    || fail "the lock was let go when crashes gave way to the default ('$(who lock-loop)'): $(start_line lock-loop 4)"
[[ $(who lock-early) == oood ]] && grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line lock-early 4)" \
    || fail "the lock was let go when early deaths gave way to the default ('$(who lock-early)'): $(start_line lock-early 4)"
[[ $(rc unset) == 0 && $(who unset) == dddd ]] && grep -q -- --safe-mode <<< "$(start_line unset 4)" \
    || fail "with no KOOMPI_HYPRLAND_BIN a crash loop no longer ends in safe mode ('$(who unset)'): $(start_line unset 4)"
(( failed )) || echo "ok   another compositor: missing, dying early, hanging or crashing, it makes way for the default, still locked, and the log says why"

# one login with another compositor, named by the mark
trial() {
    mkdir -p "$WORK/$1/state/koompi"
    echo "$WORK/other/compositor" > "$WORK/$1/state/koompi/other-compositor-once"
    BIN='' run "$@" &
}
trial t-yes keep
trial t-crash crash clean
trial t-crash-locked crash-locked clean
trial t-early noinit noinit clean
HANG=3 trial t-hang hang clean
TRIAL=3 trial t-asked asked clean
TRIAL=3 trial t-dark wait clean
trial t-back back clean
trial t-keep-back keep-back clean
TRIAL=6 trial t-lock locked-long clean
FREEZE=6 trial t-freeze freeze clean
FREEZE=6 trial t-freeze-locked freeze-locked clean
FREEZE=6 trial t-answers answers
FREEZE=6 trial t-sleeps sleeps
CLICK=1 TRIAL=3 trial t-click asked-once
mkdir -p "$WORK/t-empty/state/koompi" && : > "$WORK/t-empty/state/koompi/other-compositor-once"
BIN=Hyprland run t-empty clean &
trial t-logout clean
FREEZE=3 trial t-unasked keep
mkdir -p "$WORK/t-stuck/state/koompi/sessions"
echo "$WORK/other/compositor" > "$WORK/t-stuck/state/koompi/other-compositor-once"
chmod 500 "$WORK/t-stuck/state/koompi"
((EUID == 0)) || BIN='' run t-stuck clean &
mkdir -p "$WORK/t-missing/state/koompi"
echo "$WORK/other/nothing-here" > "$WORK/t-missing/state/koompi/other-compositor-once"
BIN='' run t-missing clean &
wait
chmod 700 "$WORK/t-stuck/state/koompi"

# $1 = case, $2 = who started, $3 = what the log says about giving up
gave_way() {
    [[ $(rc "$1") == 0 && $(who "$1") == "$2" ]] || fail "$1: rc $(rc "$1"), starts '$(who "$1")' and not '$2'"
    grep -q "other/compositor $3, starting Hyprland instead" <<< "$(log_of "$1")" || fail "$1: the session log does not say '$3': $(log_of "$1")"
    grep -q '^trial unset' "$WORK/$1/start-${#2}" || fail "$1: the default was started as a trial too"
}
gave_way t-crash od "crashed"
gave_way t-crash-locked od "crashed"
gave_way t-early ood "died twice before it was up"
gave_way t-hang od "hung for 3 s before it was up"
gave_way t-asked od "got no yes in time"
gave_way t-dark od "got no yes in time, and the shell never asked for one"
gave_way t-back od 'was left with "Go back"'
gave_way t-keep-back od 'was left with "Go back"'
gave_way t-lock od "got no yes in time, and the shell never asked for one"
gave_way t-freeze od "froze, no answer for 6 s"
gave_way t-freeze-locked od "froze, no answer for 6 s"
grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line t-crash-locked 2)" || fail "a trial's crash let go of the lock"
grep -q -- "--locked --locked-cmd .*koompi-session --relock" <<< "$(start_line t-freeze-locked 2)" || fail "a trial's freeze let go of the lock"
grep -q -- --locked <<< "$(start_line t-freeze 2)" && fail "a freeze without a lock started the default locked"
grep -q "never answered" <<< "$(log_of t-freeze)$(log_of t-answers)" && fail "an instance that hyprctl finds was not asked"
grep -q "a freeze won't be noticed" <<< "$(log_of t-unasked)" || fail "the log does not say that a compositor without a socket can't be asked: $(log_of t-unasked)"
grep -q "killed by SIGKILL" <<< "$(log_of t-freeze)" || fail "a frozen compositor was not killed"
[[ $(who t-yes) == o && $(cat "$WORK/t-yes/left") == kept ]] || fail "a yes was not taken: '$(who t-yes)', left $(cat "$WORK/t-yes/left")"
[[ $(who t-answers) == o && $(wc -l < "$WORK/t-answers/asked") -ge 3 ]] || fail "a compositor that answers was given up, or never asked: $(log_of t-answers)"
[[ $(who t-logout) == o ]] || fail "a logout from the trial started '$(who t-logout)'"
[[ $(cat "$WORK/t-lock/left-1") == "$(cat "$WORK/t-lock/left-2")" ]] || fail "the time ran while the screen was locked: $(cat "$WORK/t-lock/left-1"), $(cat "$WORK/t-lock/left-2")"
[[ $(rc t-sleeps) == 0 && $(who t-sleeps) == o ]] || fail "a compositor that is slow around the laptop's sleep was given up: '$(who t-sleeps)' $(log_of t-sleeps)"
[[ $(rc t-click) == 0 && $(who t-click) == o ]] || fail "a yes in the moment of deleting the last answer was lost: '$(who t-click)' $(log_of t-click)"
[[ $(who t-empty) == d ]] && grep -q "names no compositor" <<< "$(log_of t-empty)" || fail "an empty mark: '$(who t-empty)', and the log says: $(log_of t-empty)"
[[ $(who t-missing) == d ]] || fail "a mark that names nothing started '$(who t-missing)'"
if ((EUID)); then
    [[ $(rc t-stuck) == 0 && $(who t-stuck) == d ]] || fail "a mark that can't be removed started '$(who t-stuck)' (rc $(rc t-stuck))"
    grep -q "other-compositor-once can't be removed" <<< "$(log_of t-stuck)" || fail "the session log does not say that the mark is stuck: $(log_of t-stuck)"
fi
for name in "$WORK"/t-*; do
    name=${name##*/}
    [[ $name == t-stuck ]] || { [[ -e "$WORK/$name/state/koompi/other-compositor-once" ]] && fail "$name: the mark is still there"; }
done
compgen -G "$WORK/run/koompi-trial-*" > /dev/null && fail "a trial left its files behind"
for name in t-yes t-crash t-dark t-freeze t-logout; do
    rm -f "$WORK/$name"/start{s,-*}
    BIN='' run "$name" clean &
done
wait
for name in t-yes t-crash t-dark t-freeze t-logout; do
    [[ $(who "$name") == d ]] || fail "the login after $name started '$(who "$name")'"
done
(( failed )) || echo "ok   a trial: one login long; no yes, \"Go back\", one crash or a freeze brings the default back, and the log says why"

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
