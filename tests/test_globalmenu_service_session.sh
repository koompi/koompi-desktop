#!/usr/bin/env bash
# The global menu outlives the shell, in a Hyprland nested in headless KWin (private bus, own HOME and runtime
# dir) with the whole shell. A stand-in for koompi-global-menu.socket holds the socket and starts the daemon on
# it as systemd does (the listening socket at fd 3, LISTEN_PID); systemctl is not reachable from a test.
#   Designer, started while no shell runs, exports its menubar: Qt asks once per process whether the
#   registrar is there, and the unit's daemon already owns it (before, the shell's child came too late).
#   The shell then started shows File, from the socket.
#   The shell restarted: the same daemon, one registrar owner the whole time, File again.
#   The daemon restarted (systemctl restart): the shell reconnects and shows File again.
#   No socket (a machine without the unit): the shell's own daemon serves File, the one registrar.
# The daemon is built here, as tests/test_globalmenu.sh builds it.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_ROOT/globalmenu/target/release/koompi-global-menu-daemon"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in cargo Hyprland hyprctl kwin_wayland qs dbus-run-session jq gdbus busctl designer6; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed; the menu's life across shell restarts is not checked"; exit 0; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

( cd "$REPO_ROOT/globalmenu" && cargo build --release --quiet -p koompi-globalmenu-daemon ) || fail "the daemon did not build"

cat > "$tmp/holder.py" << 'PY'
# koompi-global-menu.socket's stand-in: holds the socket across daemon restarts. HUP restarts the daemon, TERM
# stops it and removes the socket (RemoveOnStop=yes). Each daemon's pid goes to <pidfile>.
import os, signal, socket, subprocess, sys
path, daemon, pidfile, log = sys.argv[1:5]
os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
held = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
held.bind(path)
held.listen(16)
errors = open(log, "a")
def start():
    child = subprocess.Popen(
        ["sh", "-c", 'exec 3<&"$0"; export LISTEN_PID=$$ LISTEN_FDS=1; exec "$1" --serve', str(held.fileno()), daemon],
        pass_fds=(held.fileno(),), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=errors)
    with open(pidfile, "w") as fh:
        fh.write("%d\n" % child.pid)
    return child
child = start()
def restart(*_):
    global child
    child.terminate()
    child.wait()
    child = start()
def stop(*_):
    child.terminate()
    child.wait()
    held.close()
    os.unlink(path)
    sys.exit(0)
signal.signal(signal.SIGHUP, restart)
signal.signal(signal.SIGTERM, stop)
while True:
    signal.pause()
PY

cat > "$tmp/session.sh" << 'SH'
#!/usr/bin/env bash
# the nested half: prints "ok <what>" or "FAIL <what>" per check
set -uo pipefail
REPO_ROOT=$1 BIN=$2 HOLDER=$3
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SOCK="$XDG_RUNTIME_DIR/koompi/global-menu.sock"
W="$HOME/work"
mkdir -p "$W" "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user/generated" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$HOME/.config/koompi/config.json"
jq -c ".dark | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$XDG_STATE_HOME/quickshell/user/generated/colors.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
for net in curl wget; do printf '#!/usr/bin/env bash\nexit 7\n' > "$HOME/stubs/$net"; done
cat > "$HOME/stubs/koompi-shelld" << 'STUB'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
while sleep 0.5; do
    printf '{"type":"state","service":"hyprland","state":{"connected":true,"windows":%s,"workspaces":%s,"workspaces_numbered":%s,"active_workspace":%s,"active_window":%s,"monitors":%s,"layers":{}}}\n' \
        "$(hyprctl clients -j | jq -c .)" "$(hyprctl workspaces -j | jq -c .)" \
        "$(hyprctl workspaces -j | jq -c '[.[] | select(.id >= 1 and .id <= 100)]')" \
        "$(hyprctl activeworkspace -j | jq -c .)" "$(hyprctl activewindow -j | jq -c 'if .address then . else null end')" \
        "$(hyprctl monitors -j | jq -c .)" || exit 0
done
STUB
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld" KOOMPI_GLOBAL_MENU_DAEMON="$BIN"

QS="" HELD="" SAMPLER="" APP=""
cleanup() {
    [[ -n $SAMPLER ]] && kill "$SAMPLER" 2> /dev/null
    [[ -n $APP ]] && kill "$APP" 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    [[ -n $HELD ]] && { kill "$HELD" 2> /dev/null; wait "$HELD" 2> /dev/null; }
}
trap cleanup EXIT
check() { if eval "$2"; then echo "ok $1"; else echo "FAIL $1"; fi; }
owner() { gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.GetNameOwner com.canonical.AppMenu.Registrar 2> /dev/null | grep -o ':[0-9.]*'; }
owner_pid() { gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.GetConnectionUnixProcessID "$1" 2> /dev/null | grep -o '[0-9]\+' | tail -1; }
menus() { qs -c koompi ipc call globalmenu menus 2> /dev/null; }
await() { local i; for ((i = 0; i < ${WAIT:-60}; i++)); do eval "$1" && return 0; sleep 0.25; done; return 1; }
start_shell() {
    qs -c koompi >> "$W/qs.log" 2>&1 &
    QS=$!
    WAIT=240 await 'qs -c koompi ipc show > /dev/null 2>&1'
}
stop_shell() { kill "$QS"; wait "$QS" 2> /dev/null; QS=""; }
# this session's daemons: the binary under test, with this runtime dir
# with GM_KEEP=<dir>, the bar's left end as it is
shot() { [[ -n ${GM_KEEP:-} ]] && command -v grim > /dev/null && grim -g "0,0 900x60" "$GM_KEEP/$1.png" 2> /dev/null; sleep 0; }
daemons() {
    local pid n=0
    for pid in $(pgrep -u "$(id -u)" -f "^$BIN( |$)"); do
        grep -qzxF "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" "/proc/$pid/environ" 2> /dev/null && n=$((n + 1))
    done
    echo "$n"
}
# the connections of a process, and whether one of them exports a Qt menubar (/MenuBar/<n>)
exports_menubar() {
    local name
    for name in $(gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
        --method org.freedesktop.DBus.ListNames | grep -o "':[0-9.]*'" | tr -d "'"); do
        [[ $(owner_pid "$name") == "$1" ]] || continue
        busctl --user --list tree "$name" 2> /dev/null | grep -q '^/MenuBar/[0-9]' && return 0
    done
    return 1
}

python3 -I "$HOLDER" "$SOCK" "$BIN" "$W/daemon.pid" "$W/daemon.log" &
HELD=$!
await '[[ -S $SOCK && -n $(owner) ]]'
check "the unit's daemon owns the registrar before any app or shell" '[[ -n $(owner) ]]'

# the shell is down: Designer starts the way a login app does
hyprctl dispatch 'hl.dsp.exec_cmd("env QT_QPA_PLATFORM=wayland designer6")' > /dev/null
await '[[ $(hyprctl clients -j | jq length) -ge 1 ]]'
APP=$(hyprctl clients -j | jq -r '.[0].pid // empty')
WAIT=80 await 'exports_menubar "$APP"'
check "Designer, started while no shell runs, exports its menubar" 'exports_menubar "$APP"'

start_shell
WAIT=80 await '[[ $(menus) == "socket [\"File\""* ]]'
check "the shell started after Designer shows File, from the socket: $(menus)" '[[ $(menus) == "socket [\"File\""* ]]'
sleep 2; shot 1-socket

# a shell restart, the registrar owner sampled throughout
daemon=$(cat "$W/daemon.pid") held=$(owner)
( while :; do printf '%s\n' "$(owner)" >> "$W/owners"; sleep 0.1; done ) &
SAMPLER=$!
stop_shell
sleep 1
check "the daemon keeps running while no shell runs" 'kill -0 "$daemon"'
start_shell
WAIT=80 await '[[ $(menus) == "socket [\"File\""* ]]'
kill "$SAMPLER"; wait "$SAMPLER" 2> /dev/null; SAMPLER=""
check "the restarted shell shows File again, from the socket: $(menus)" '[[ $(menus) == "socket [\"File\""* ]]'
sleep 2; shot 2-shell-restarted
check "the same daemon serves it" '[[ $(cat "$W/daemon.pid") == "$daemon" ]] && kill -0 "$daemon"'
check "one registrar owner the whole time: $(sort -u "$W/owners" | tr '\n' ' ')" '[[ $(sort -u "$W/owners") == "$held" ]]'
check "one daemon runs" '[[ $(daemons) == 1 ]]'

# systemctl restart koompi-global-menu.service, as ./setup update does when the binary changed
kill -HUP "$HELD"
await '[[ $(cat "$W/daemon.pid") != "$daemon" ]]'
sleep 1
WAIT=80 await '[[ $(menus) == "socket [\"File\""* ]]'
check "after a daemon restart the shell shows File again: $(menus)" '[[ $(menus) == "socket [\"File\""* ]]'
check "and the new daemon owns the registrar" '[[ $(owner_pid "$(owner)") == "$(cat "$W/daemon.pid")" ]]'

# no unit: the socket goes, the shell falls back to a daemon of its own
kill "$HELD"; wait "$HELD" 2> /dev/null; HELD=""
WAIT=80 await '[[ $(menus) == "child [\"File\""* ]]'
check "with no socket the shell's own daemon serves File: $(menus)" '[[ $(menus) == "child [\"File\""* ]]'
sleep 2; shot 3-fallback
check "and it is the one daemon and the registrar owner" '[[ $(daemons) == 1 && -n $(owner) ]]'

grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not defined' "$W/qs.log" | grep -i globalmenu \
    | sed 's/^/FAIL the shell logged: /' | head -5
cp "$W/qs.log" "$W/daemon.log" "${GM_KEEP:-/nonexistent}/" 2> /dev/null || true
exit 0
SH

out="$("$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$tmp/session.sh" "$REPO_ROOT" "$BIN" "$tmp/holder.py")"
status=$?
[[ $status == 77 ]] && { echo "skip: no Hyprland or kwin_wayland; the menu's life across shell restarts is not checked"; exit 0; }
printf '%s\n' "$out" | grep -E '^(ok|FAIL) '
[[ $status == 0 ]] || fail "the nested session did not run (status $status): $(tail -5 <<< "$out")"
grep -q '^ok ' <<< "$out" || fail "the nested session checked nothing: $(tail -5 <<< "$out")"
grep -q '^FAIL ' <<< "$out" && fail "the global menu does not outlive the shell"
echo "ok: the global menu outlives the shell"
