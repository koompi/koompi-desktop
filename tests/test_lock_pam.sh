#!/usr/bin/env bash
# The lock screen's PAM stacks, checked at the source and driven for real where
# that needs neither a password nor the fingerprint reader:
#   - the fingerprint stack ends in an explicit deny and its directory carries
#     an `other` that denies, so libpam has nothing to fall through to;
#   - the shell only unlocks on PamResult.Success and treats a PamContext that
#     cannot start as a failed attempt;
#   - a password check that never answers is given up, and the next one is heard
#     (driven with a PAM module that sleeps);
#   - a PamContext pointed at a missing or unloadable config never reports
#     success (probed with `qs -p` against temp directories; pam_fprintd is
#     never loaded, so fprintd and the reader are never touched).
# What cannot be automated: a successful password or fingerprint unlock, since
# both need the real credential. The password stack is the system's own
# /etc/pam.d/login (Quickshell's default), which this repo does not ship.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LOCK="$REPO_ROOT/dots/.config/quickshell/koompi/modules/common/panels/lock"
PAM="$LOCK/pam"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# --- fingerprint stack -------------------------------------------------------
[[ -f "$PAM/fprintd.conf" ]] || fail "pam/fprintd.conf is missing"
[[ -f "$PAM/other" ]] || fail "pam/other is missing (libpam looks it up for every service in the directory)"
mapfile -t auth_lines < <(grep -E '^auth[[:space:]]' "$PAM/fprintd.conf")
[[ ${#auth_lines[@]} -eq 2 ]] || fail "pam/fprintd.conf must have exactly two auth lines, has ${#auth_lines[@]}"
grep -qE '^auth[[:space:]]+sufficient[[:space:]]+pam_fprintd\.so[[:space:]]*$' <<< "${auth_lines[0]}" \
    || fail "pam/fprintd.conf first auth line is not 'auth sufficient pam_fprintd.so'"
grep -qE '^auth[[:space:]]+required[[:space:]]+pam_deny\.so[[:space:]]*$' <<< "${auth_lines[1]}" \
    || fail "pam/fprintd.conf does not end its auth stack with 'auth required pam_deny.so'"
for type in auth account password session; do
    grep -qE "^${type}[[:space:]]+required[[:space:]]+pam_deny\.so[[:space:]]*$" "$PAM/other" \
        || fail "pam/other does not deny '$type'"
done
grep -rq 'pam_permit' "$PAM" && fail "pam/ contains pam_permit"
echo "ok   pam/: fprintd.conf is sufficient pam_fprintd + required pam_deny; other denies all four types"

# --- the shell's handling ------------------------------------------------------
ctx="$LOCK/LockContext.qml"
check="$LOCK/PasswordCheck.qml"
unlocks="$(grep -c 'root.unlocked(root.targetAction)' "$ctx")"
[[ "$unlocks" -eq 2 ]] || fail "LockContext emits unlocked from $unlocks places, expected 2 (password, fingerprint)"
grep -B1 'root.unlocked(root.targetAction)' "$ctx" | grep -q 'onPassed: {' || fail "LockContext unlocks for a password without PasswordCheck's passed"
grep -B2 'root.unlocked(root.targetAction)' "$ctx" | grep -q 'if (result == PamResult.Success) {' \
    || fail "LockContext unlocks for a finger outside an 'if (result == PamResult.Success)' branch"
[[ "$(grep -c 'root.passed()' "$check")" -eq 1 ]] || fail "PasswordCheck says passed from more than one place"
grep -B1 'root.passed()' "$check" | grep -q 'if (result == PamResult.Success) {' \
    || fail "PasswordCheck says passed outside an 'if (result == PamResult.Success)' branch"
grep -q 'if (!passwordCheck.start(root.currentText))' "$ctx" || fail "LockContext ignores a password check that cannot start (field stays disabled forever)"
grep -q 'if (!fingerPam.start())' "$ctx" || fail "LockContext ignores fingerPam.start() returning false"
[[ "$(grep -h 'configDirectory:' "$ctx" "$check" | grep -vc 'property alias')" -eq 1 ]] || fail "more than one PamContext overrides configDirectory"
grep -q 'config: "fprintd.conf"' "$ctx" || fail "fingerprint PamContext no longer uses fprintd.conf"
grep -q 'SetLockedHint' "$LOCK/LockScreen.qml" || fail "LockScreen does not publish the lock through logind's LockedHint"
echo "ok   LockContext: unlock gated on PamResult.Success twice, start() failures handled; LockScreen sets LockedHint"

if [[ ! -f /etc/pam.d/login ]]; then
    echo "note: /etc/pam.d/login is missing on this machine; the password PamContext (Quickshell default config 'login') cannot start here"
fi

if ! command -v qs > /dev/null 2>&1; then
    echo "skip: quickshell (qs) not installed, static checks only"
    exit 0
fi

# --- PamContext against broken configs ------------------------------------------
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/probe" "$WORK/self-contained" "$WORK/bare" "$WORK/control" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"

# Each "[probe]" line goes to the file LOCK_PAM_OUT names, written through before the probe goes on and before it quits,
# so a line the log loses on the way out cannot fail a check; the log keeps them too, beside Quickshell's PAM lines.
cat > "$WORK/probe/probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

ShellRoot {
    id: root
    property string said: ""
    function say(line) {
        console.log("[probe] " + line);
        root.said += "[probe] " + line + "\n";
        out.setText(root.said);
    }
    FileView {
        id: out
        path: Quickshell.env("LOCK_PAM_OUT")
        blockWrites: true
        preload: false
        printErrors: false
    }
    PamContext {
        id: ctx
        configDirectory: Quickshell.env("LOCK_PAM_DIR")
        config: Quickshell.env("LOCK_PAM_CONFIG")
        onPamMessage: {
            root.say("message=" + JSON.stringify(this.message) + " responseRequired=" + this.responseRequired);
            if (this.responseRequired) this.respond("");
        }
        onCompleted: r => { root.say("completed=" + r + " success=" + (r === PamResult.Success)); Qt.callLater(Qt.quit); }
    }
    Component.onCompleted: {
        const started = ctx.start();
        root.say("start=" + started);
        // quit() before the event loop runs is dropped; callLater lands inside it.
        if (!started) Qt.callLater(Qt.quit);
    }
}
QML

# probe NAME DIR CONFIG [FILE]: runs the probe and prints the "[probe]" lines it wrote to $WORK/NAME.out, then "[qs] exit=N in
# S s": a probe the timeout stopped reads as one, not as a line gone missing. Its log, with Quickshell's PAM lines, is
# $WORK/NAME.log.
# Quickshell asks PAM in a fork of itself. When another thread holds the C library's time zone at that moment, the fork waits
# for it for good, at its first line to syslog (tzset_lock, seen with gdb: 2 of 388 on a busy machine). The lock screen gives
# such a check up (PasswordCheck, driven below); a bare PamContext can't, so a probe that started a check and had to be
# stopped is run once more, and asked_twice says so in its line.
probe() {
    local start rc try
    for try in 1 2; do
        start=$SECONDS
        rm -f -- "$WORK/$1.out"
        env -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=offscreen HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
            QT_LOGGING_RULES="quickshell.service.pam*=true" LOCK_PAM_DIR="$2" LOCK_PAM_CONFIG="$3" LOCK_PAM_OUT="$WORK/$1.out" \
            timeout 20 qs -p "$WORK/probe/${4:-probe}.qml" > "$WORK/$1.log" 2>&1
        rc=$?
        [[ $rc -eq 124 && $try -eq 1 && "$(cat -- "$WORK/$1.out" 2> /dev/null)" == "[probe] start=true" ]] || break
        touch "$WORK/$1.twice"
    done
    cat -- "$WORK/$1.out" 2> /dev/null
    echo "[qs] exit=$rc in $((SECONDS - start)) s"
}
asked_twice() { [[ ! -e "$WORK/$1.twice" ]] || printf ', at the second try: the first check never answered'; }
# probe_log NAME: the end of that probe's log, for a failure
probe_log() { sed 's/\x1b\[[0-9;]*m//g' "$WORK/$1.log" | grep -vE 'qmlscanner|^\s*$' | tail -12; }

# The shipped stack with pam_fprintd replaced by a module that cannot be
# loaded: the shape the lock screen runs when the module is missing.
sed 's#[[:space:]]pam_fprintd\.so#\t/nonexistent/pam_fprintd.so#' "$PAM/fprintd.conf" > "$WORK/self-contained/fprintd.conf"
cp "$PAM/other" "$WORK/self-contained/other"
grep -q '/nonexistent/pam_fprintd.so' "$WORK/self-contained/fprintd.conf" || fail "could not rewrite pam_fprintd.so to an unloadable path"
# The stack as it shipped before: one sufficient line, no deny, no other.
printf 'auth    sufficient    /nonexistent/pam_fprintd.so\n' > "$WORK/bare/fprintd.conf"
# Positive control: proves the probe reports success when libpam grants it.
# Carries `other` too, so only the bare directory can log the missing-default line.
printf 'auth    sufficient    pam_permit.so\n' > "$WORK/control/permit.conf"
cp "$PAM/other" "$WORK/control/other"

# --- a check that never answers -----------------------------------------------
# What a fork stuck on a lock it cannot get looks like from here: it asks for the
# password, and nothing comes back.
cp "$check" "$WORK/probe/PasswordCheck.qml"
printf 'auth    required    pam_exec.so expose_authtok /usr/bin/sleep 7\n' > "$WORK/control/hang.conf"
printf 'auth    optional    pam_echo.so Three wrong ones.\nauth    required    pam_deny.so\n' > "$WORK/control/deny.conf"
cat > "$WORK/probe/hang.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    property string said: ""
    property double began: 0
    property var turns: ["hang.conf", "hang.conf", "deny.conf", "permit.conf"]
    function say(line) {
        root.said += "[probe] " + check.config + " " + line + "\n";
        out.setText(root.said);
        // From inside the check's own signal, as the lock screen does when somebody is quick.
        Qt.callLater(root.next);
    }
    function next() {
        if (root.turns.length === 0) return Qt.quit();
        check.config = root.turns.shift();
        root.began = Date.now();
        if (!check.start("a password")) root.say("cannot start");
    }
    FileView {
        id: out
        path: Quickshell.env("LOCK_PAM_OUT")
        blockWrites: true
        preload: false
        printErrors: false
    }
    PasswordCheck {
        id: check
        configDirectory: Quickshell.env("LOCK_PAM_DIR")
        patience: 500
        onPassed: root.say("passed")
        onRefused: why => root.say("refused, " + why)
        // Only the least it waits: a busy machine may take any time on top.
        onLost: root.say("lost" + (root.turns.length > 2 || Date.now() - root.began >= 1000 ? "" : " too soon"))
    }
    Component.onCompleted: root.next()
}
QML

journal_since="$(date '+%Y-%m-%d %H:%M:%S')"
sleep 1

out="$(probe missing "$WORK/self-contained" "missing.conf")"
grep -q '^\[probe\] start=false' <<< "$out" || fail "missing config: PamContext.start() should return false, got: $out"
grep -q 'completed=' <<< "$out" && fail "missing config: PamContext completed anyway: $out"
echo "ok   missing config: start() is false and nothing completes"

out="$(probe unloadable "$WORK/self-contained" "fprintd.conf")"
grep -q '^\[probe\] start=true' <<< "$out" || fail "unloadable module: PamContext did not start: $out; its log: $(probe_log unloadable)"
grep -q 'completed=.*success=false' <<< "$out" || fail "unloadable module: expected a non-success completion, got: $out; its log: $(probe_log unloadable)"
grep -q 'finger' <<< "$out" && fail "unloadable module: the probe reached fprintd: $out"
echo "ok   shipped stack with an unloadable pam_fprintd: completes without success ($(grep -o 'completed=[0-9]*' <<< "$out")$(asked_twice unloadable))"

out="$(probe bare "$WORK/bare" "fprintd.conf")"
grep -q 'completed=.*success=false' <<< "$out" || fail "bare sufficient-only stack: expected a non-success completion, got: $out; its log: $(probe_log bare)"
echo "ok   sufficient-only stack with an unloadable module: libpam's own fallback also denies ($(grep -o 'completed=[0-9]*' <<< "$out")$(asked_twice bare))"

out="$(probe control "$WORK/control" "permit.conf")"
grep -q 'completed=0 success=true' <<< "$out" || fail "positive control: pam_permit should succeed, got: $out; its log: $(probe_log control)"
echo "ok   positive control: the probe reports success when libpam grants it$(asked_twice control)"

out="$(probe hang "$WORK/control" "" hang)"
want='[probe] hang.conf lost
[probe] hang.conf lost
[probe] deny.conf refused, Three wrong ones.
[probe] permit.conf passed'
[[ "$(grep '^\[probe\]' <<< "$out")" == "$want" ]] || fail "a check that never answers: expected
$want
got:
$out
its log: $(probe_log hang)"
echo "ok   a check that never answers is given up, the next one gets twice as long, and the one after is heard"

# only this run's probes: their command line names $WORK, so another suite's lock test running at the same time does not count
if journalctl -q --since "$journal_since" -o json 2>/dev/null \
    | jq -r --arg w "$WORK" 'select((._CMDLINE // "") | contains($w)) | .MESSAGE // empty' > "$WORK/journal.txt" 2>/dev/null; then
    hits="$(grep -c 'no default config other' "$WORK/journal.txt")"
    # The bare directory has no `other`, so exactly that run must have logged it.
    [[ "$hits" -ge 1 ]] || { echo "note: journal shows no '_pam_init_handlers' line at all; cannot check the other-file effect"; exit 0; }
    [[ "$hits" -eq 1 ]] || fail "expected only the bare directory to log 'no default config other', journal has $hits lines"
    echo "ok   journal: only the directory without 'other' logged '_pam_init_handlers: no default config other'"
else
    echo "skip: system journal not readable, other-file journal check not run"
fi
