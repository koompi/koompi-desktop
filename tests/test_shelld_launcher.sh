#!/usr/bin/env bash
# How the shell starts koompi-shelld. ShellServices runs alone, offscreen and on a private bus, from a copy laid out as
# ~/.config/quickshell/koompi is on an installed machine, with stubs in place of the daemon:
#   - no binary: one line says so, and nothing is retried or looked for anywhere else
#   - a binary that exits before its hello is retried, each time later than the last
#   - with no KOOMPI_SHELLD, the one setups.sh installs in ~/.local/bin is the one started
#   - a service the daemon cannot reach is logged with the daemon's reason
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SERVICE="$REPO_ROOT/dots/.config/quickshell/koompi/services/ShellServices.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }
# ok LINE: printed only when nothing failed since the last ok
mark=0
ok() { (( failed == mark )) && echo "ok   $1"; mark=$failed; }

for tool in qs dbus-run-session; do
    command -v "$tool" > /dev/null || { echo "skip: no $tool"; exit 0; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SHELL_DIR="$WORK/home/.config/quickshell/koompi"
mkdir -p "$SHELL_DIR/services" "$WORK/home/.local/bin" "$WORK/rt"
chmod 700 "$WORK/rt"
cp "$SERVICE" "$SHELL_DIR/services/"

cat > "$SHELL_DIR/probe.qml" <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    Component.onCompleted: ShellServices.subscribe("network")
    Timer {
        interval: Number(Quickshell.env("PROBE_MS"))
        running: true
        onTriggered: Qt.quit()
    }
}
QML

# a daemon that dies before it says anything, noting when each copy started
cat > "$WORK/dies" <<SH
#!/usr/bin/env bash
date +%s.%N >> "$WORK/dies.starts"
exit 1
SH
# the installed daemon: a hello, and the network outage a seat without NetworkManager reports
cat > "$WORK/home/.local/bin/koompi-shelld" <<SH
#!/usr/bin/env bash
echo started >> "$WORK/installed.starts"
echo '{"type":"hello","protocol":1}'
while IFS= read -r line; do
    [[ \$line == *'"subscribe"'* ]] \\
        && echo '{"type":"unavailable","service":"network","reason":"no_daemon","message":"probe-reason: NetworkManager is not on the bus"}'
done
SH
chmod +x "$WORK/dies" "$WORK/home/.local/bin/koompi-shelld"

# probe NAME MS [VAR=VALUE...]: ShellServices for MS milliseconds; Quickshell's log is $WORK/NAME.log
probe() {
    local name=$1 ms=$2
    shift 2
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u KOOMPI_SHELLD \
        -u XDG_CONFIG_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME -u XDG_DATA_HOME \
        QT_QPA_PLATFORM=offscreen HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" PROBE_MS="$ms" "$@" \
        dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- \
        timeout $((ms / 1000 + 20)) qs -p "$SHELL_DIR/probe.qml" > "$WORK/$name.log" 2>&1
}
log_tail() { sed 's/\x1b\[[0-9;]*m//g' "$WORK/$1.log" | grep -vE 'qmlscanner|^\s*$' | tail -8; }

# 1. No binary: told once, never forked again, and no path under the shell's own folder is tried.
probe none 7000 KOOMPI_SHELLD="$WORK/none/koompi-shelld"
said="$(grep -c 'no koompi-shelld at' "$WORK/none.log")"
[[ $said == 1 ]] || { log_tail none; fail "with no binary the shell said so $said times in 7 s, not once"; }
grep -q 'No such file or directory' "$WORK/none.log" \
    && { log_tail none; fail "with no binary the shell still tries to run one"; }
grep -q 'shell-services/target' "$WORK/none.log" \
    && fail "the shell looks for a build in a checkout, which an installed machine resolves under /home"
ok "no binary: one line in the log, no retry, no path outside KOOMPI_SHELLD"

# 2. A binary that dies before its hello: retried after 3 s, then 6 s; at a fixed 3 s it is four starts in 10 s.
probe dies 10500 KOOMPI_SHELLD="$WORK/dies"
starts="$(wc -l < "$WORK/dies.starts" 2> /dev/null || echo 0)"
gaps="$(awk 'NR > 1 { printf "%.1f ", $1 - last } { last = $1 }' "$WORK/dies.starts" 2> /dev/null)"
read -r first second _ <<< "$gaps"
if [[ $starts != 3 ]] || ! awk -v a="${first:-0}" -v b="${second:-0}" 'BEGIN { exit !(a >= 2 && b >= 1.5 * a) }'; then
    log_tail dies
    fail "a daemon that dies at once started $starts times in 10 s, ${gaps:-no gaps} s apart; want 3, each gap at least 1.5x the last"
fi
ok "a daemon that dies at once: $starts starts, ${gaps% } s apart"

# 3. No KOOMPI_SHELLD: the installed one runs. Its outage reaches the log with the daemon's reason, which is all a
#    person looking at an empty wifi list has to go on.
probe installed 4000
[[ -s "$WORK/installed.starts" ]] || { log_tail installed; fail "with no KOOMPI_SHELLD, ~/.local/bin/koompi-shelld was not started"; }
ok "with no KOOMPI_SHELLD the one in ~/.local/bin is started"
grep -q 'network unavailable: no_daemon - probe-reason: NetworkManager is not on the bus' "$WORK/installed.log" \
    || { log_tail installed; fail "a service's outage left its reason out of the shell log"; }
ok "an outage is in the shell log with the daemon's reason"

(( failed == 0 )) || exit 1
echo "ok"
