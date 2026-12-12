#!/usr/bin/env bash
# The global menu daemon as a user service, koompi-global-menu.service on
# koompi-global-menu.socket. Qt asks once per process whether anyone owns
# com.canonical.AppMenu.Registrar, so the daemon must own it before the login apps
# start and keep it across shell restarts (the nested half is
# test_globalmenu_service_session.sh). Here, without a session:
#   the units: systemd-analyze verify; Type=notify, Before=graphical-session.target,
#   which the generated app-*@autostart.service units come After; one socket path for
#   the unit, the daemon and the shell; ExecStart finds the daemon where the shell does.
#   ./setup's step: places and enables both units, starts them in a running graphical
#   session, restarts the service only when the binary changed, and starts nothing
#   outside a session or without a user manager.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
UNITS="$REPO_ROOT/dots/.config/systemd/user"
SERVICE="$UNITS/koompi-global-menu.service"
SOCKET="$UNITS/koompi-global-menu.socket"
QML="$REPO_ROOT/dots/.config/quickshell/koompi/services/GlobalMenuService.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

[[ -f $SERVICE && -f $SOCKET ]] || { fail "koompi-global-menu.service or .socket is missing from dots/.config/systemd/user"; exit 1; }
key() { sed -n "s/^$2=//p" "$1"; }

# --- the units
if command -v systemd-analyze > /dev/null; then
    out="$(systemd-analyze --user verify "$SERVICE" "$SOCKET" 2>&1)" || fail "systemd-analyze verify: $out"
    [[ -z $out ]] || fail "systemd-analyze verify warns: $out"
else
    echo "skip: no systemd-analyze, the units are not verified"
fi
[[ $(key "$SERVICE" Type) == notify ]] || fail "the service is not Type=notify, so it counts as started before it owns the registrar"
[[ " $(key "$SERVICE" Before) " == *" graphical-session.target "* ]] \
    || fail "the service is not Before=graphical-session.target, which the login apps come after"
[[ " $(key "$SERVICE" Before) " == *" xdg-desktop-autostart.target "* ]] || fail "the service is not Before=xdg-desktop-autostart.target"
[[ $(key "$SERVICE" WantedBy) == graphical-session.target ]] || fail "the service is not WantedBy=graphical-session.target"
[[ $(key "$SERVICE" PartOf) == graphical-session.target ]] || fail "the service does not stop with the session"
[[ $(key "$SERVICE" Restart) == on-failure ]] || fail "a crashed daemon is not restarted"
[[ $(key "$SERVICE" RestartPreventExitStatus) == 127 ]] || fail "a missing daemon (exit 127) is restarted forever"
[[ $(key "$SERVICE" Also) == koompi-global-menu.socket ]] || fail "enabling the service does not enable the socket"
[[ $(key "$SOCKET" WantedBy) == sockets.target ]] || fail "the socket is not WantedBy=sockets.target"
[[ $(key "$SOCKET" RemoveOnStop) == yes ]] || fail "a stopped socket leaves its path behind, so the shell never falls back"

# Login apps: the generator's units are After=graphical-session.target, so a unit Before= it starts first.
gen=/usr/lib/systemd/user-generators/systemd-xdg-autostart-generator
if [[ -x $gen ]]; then
    mkdir -p "$tmp/xdg/autostart" "$tmp/gen"
    printf '[Desktop Entry]\nType=Application\nName=A login app\nExec=true\n' > "$tmp/xdg/autostart/org.koompi.login-app.desktop"
    XDG_CONFIG_HOME="$tmp/xdg" XDG_CONFIG_DIRS="$tmp/none" "$gen" "$tmp/gen" "$tmp/gen" "$tmp/gen" 2> /dev/null
    app="$(find "$tmp/gen" -name 'app-*autostart.service' | head -1)"
    if [[ -z $app ]]; then
        fail "the autostart generator wrote no unit for a login app"
    else
        [[ " $(key "$app" After) " == *" graphical-session.target "* ]] \
            || fail "a login app's generated unit is not After=graphical-session.target: $(key "$app" After)"
    fi
else
    echo "skip: no systemd-xdg-autostart-generator to order the login apps against"
fi

# One path: the socket unit's, the daemon's default, the shell's.
[[ $(key "$SOCKET" ListenStream) == "%t/koompi/global-menu.sock" ]] || fail "the socket unit listens at $(key "$SOCKET" ListenStream)"
grep -q 'pub const SOCKET_NAME: &str = "koompi/global-menu.sock";' "$REPO_ROOT/globalmenu/daemon/src/serve.rs" \
    || fail "the daemon's default socket is not koompi/global-menu.sock"
grep -qF '"/koompi/global-menu.sock"' "$QML" || fail "the shell does not connect to \$XDG_RUNTIME_DIR/koompi/global-menu.sock"

# ExecStart, as systemd hands it to sh: %h is the home, $$ a dollar.
exec_start="$(key "$SERVICE" ExecStart)"
mkdir -p "$tmp/home/.local/bin" "$tmp/pkg"
line="${exec_start//%h/$tmp/home}"
line="${line//\$\$/\$}"
line="${line//\/usr\/lib\/koompi\//$tmp/pkg/}"
for where in "$tmp/home/.local/bin" "$tmp/pkg"; do
    printf '#!/bin/sh\necho "%s $*"\n' "$where" > "$where/koompi-global-menu-daemon"
done
chmod +x "$tmp/pkg/koompi-global-menu-daemon"
got="$(eval "$line")"
[[ $got == "$tmp/pkg --serve" ]] || fail "with only the package's daemon, ExecStart ran '$got'"
chmod +x "$tmp/home/.local/bin/koompi-global-menu-daemon"
got="$(eval "$line")"
[[ $got == "$tmp/home/.local/bin --serve" ]] || fail "./setup's ~/.local/bin copy does not come first: '$got'"
rm -f "$tmp/home/.local/bin/koompi-global-menu-daemon" "$tmp/pkg/koompi-global-menu-daemon"
(eval "$line") 2> /dev/null
[[ $? == 127 ]] || fail "with no daemon installed ExecStart does not exit 127"

# --- ./setup's step
stub="$tmp/bin"
mkdir -p "$stub"
cat > "$stub/systemctl" << 'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_LOG"
case "$*" in
    "--user show --property=Version") [[ -n $STUB_MANAGER ]] ;;
    "--user is-active --quiet graphical-session.target") [[ -n $STUB_SESSION ]] ;;
    "--user is-active --quiet koompi-global-menu.service") [[ -n $STUB_ACTIVE ]] ;;
    *) exit 0 ;;
esac
SH
chmod +x "$stub/systemctl"

# $1 manager, $2 graphical session, $3 service active, $4 the build differs from the installed binary
run_step() {
    local home="$tmp/step/home"
    rm -rf "$tmp/step"
    mkdir -p "$home/.local/bin" "$tmp/step/cache/koompi/build/globalmenu/release"
    printf 'old\n' > "$home/.local/bin/koompi-global-menu-daemon"
    printf '%s\n' "$4" > "$tmp/step/cache/koompi/build/globalmenu/release/koompi-global-menu-daemon"
    : > "$tmp/step/log"
    PATH="$stub:$PATH" HOME="$home" NO_COLOR=1 KOOMPI_RUN_RETRIES=0 STUB_LOG="$tmp/step/log" \
        STUB_MANAGER="$1" STUB_SESSION="$2" STUB_ACTIVE="$3" \
        XDG_CACHE_HOME="$tmp/step/cache" XDG_CONFIG_HOME="$home/.config" XDG_BIN_HOME="$home/.local/bin" \
        bash -c '
            set -uo pipefail
            REPO_ROOT="$1"; readonly REPO_ROOT
            ASSUME_YES=true
            source "$REPO_ROOT/sdata/lib/common.sh"
            source "$REPO_ROOT/sdata/install/setups.sh"
            cargo_usable() { return 0; }
            run_in_dir() { :; }
            setup_globalmenu_rs
        ' _ "$REPO_ROOT" > "$tmp/step/out" 2>&1 || fail "the step failed: $(cat "$tmp/step/out")"
    for unit in koompi-global-menu.socket koompi-global-menu.service; do
        cmp -s "$UNITS/$unit" "$home/.config/systemd/user/$unit" || fail "the step did not place $unit"
    done
}
did() { grep -qxF -- "$1" "$tmp/step/log"; }

run_step yes yes "" old
did "--user enable koompi-global-menu.socket koompi-global-menu.service" || fail "the step does not enable both units: $(cat "$tmp/step/log")"
did "--user start koompi-global-menu.socket koompi-global-menu.service" \
    || fail "an update in a running session does not start the unit: $(cat "$tmp/step/log")"
did "--user restart koompi-global-menu.service" && fail "an unchanged daemon was restarted"

run_step yes yes yes new
did "--user restart koompi-global-menu.service" || fail "a changed daemon does not restart the running service: $(cat "$tmp/step/log")"
grep -qx 'new' "$tmp/step/home/.local/bin/koompi-global-menu-daemon" || fail "the new daemon was not installed"

run_step yes yes yes old
did "--user restart koompi-global-menu.service" && fail "the service was restarted onto the same daemon"

run_step yes "" "" new
did "--user enable koompi-global-menu.socket koompi-global-menu.service" || fail "outside a graphical session the units are not enabled"
grep -qE -- '--user (start|restart)' "$tmp/step/log" && fail "outside a graphical session the step started the unit: $(cat "$tmp/step/log")"

run_step "" "" "" new
grep -q -- 'enable' "$tmp/step/log" && fail "with no user manager the step still called systemctl enable"
grep -q 'enable the global menu after your next login' "$tmp/step/out" || fail "with no user manager the step does not say what to run"

(( failed == 0 )) || exit 1
echo "ok: koompi-global-menu.service starts before the login apps, and setup places, enables and restarts it"
