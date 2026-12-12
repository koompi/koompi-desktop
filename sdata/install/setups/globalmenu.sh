# shellcheck shell=bash
# Sourced by sdata/install/setups.sh. The global menu daemon: globalmenu/, Rust.

# This binary fills the bar's app menus (File, Edit...). It is the only
# implementation, so without cargo there is no menu at all, and setup says so
# rather than leaving the user to find an empty bar.
setup_globalmenu_rs() {
    step "Global menu daemon"
    local src="$REPO_ROOT/globalmenu"
    local build_root="$XDG_CACHE_HOME/koompi/build/globalmenu"
    local binary="$build_root/release/koompi-global-menu-daemon"
    local installed="$XDG_BIN_HOME/koompi-global-menu-daemon" changed=false
    [[ -f "$src/Cargo.toml" ]] || { warn "globalmenu source not found, skipping; the bar will show no app menus"; return 0; }
    if ! cargo_usable; then
        warn "cargo ${RUST_MIN} or newer not found: the global menu daemon is not built, so the bar shows no app menus (File, Edit...)."
        warn "Install Rust (pacman -S rust), then re-run: ./setup install --only-setups"
        # an earlier build, or the koompi-shell package's, can still run as the unit
        if [[ -x "$installed" || -x /usr/lib/koompi/koompi-global-menu-daemon ]]; then
            setup_globalmenu_unit false
        fi
        return 0
    fi
    # nothing generated lands in the checkout
    run_in_dir "$src" cargo build --release --locked --target-dir "$build_root"
    cmp -s "$binary" "$installed" || changed=true
    run install -Dm755 "$binary" "$XDG_BIN_HOME/koompi-global-menu-daemon"
    manifest_add "$installed"
    ok "koompi-global-menu-daemon installed"
    setup_globalmenu_unit "$changed"
}

# koompi-global-menu.service runs the daemon for the whole session: before the login
# apps, because Qt asks once per process whether a registrar exists, and across shell
# restarts. The files step would place the units too, but it runs after this step,
# and the run that installs them is the one that has to start them.
# $1: true when the daemon binary changed, so a running service is restarted onto it.
# Under the screen lock this restarts nothing visible: the shell reconnects behind it.
setup_globalmenu_unit() {
    local changed="$1" units="$XDG_CONFIG_HOME/systemd/user" unit
    local -a names=(koompi-global-menu.socket koompi-global-menu.service)
    for unit in "${names[@]}"; do
        run install -Dm644 "$REPO_ROOT/dots/.config/systemd/user/$unit" "$units/$unit"
        manifest_add "$units/$unit"
    done
    if ! systemd_user_running; then
        warn "no user systemd manager here; enable the global menu after your next login: systemctl --user enable ${names[*]}"
        return 0
    fi
    try systemctl --user daemon-reload || warn "could not reload the user manager"
    try systemctl --user enable "${names[@]}" \
        || { warn "could not enable ${names[*]}; the shell starts the menu daemon itself"; return 0; }
    if ! systemctl --user is-active --quiet graphical-session.target; then
        info "the global menu starts with your next graphical login"
        return 0
    fi
    if [[ "$changed" == true ]] && systemctl --user is-active --quiet koompi-global-menu.service; then
        try systemctl --user restart koompi-global-menu.service \
            || warn "could not restart koompi-global-menu.service; it keeps the old daemon until your next login"
        return 0
    fi
    # the first time, it takes the registrar name from the shell's own daemon, which the shell restart below stops
    try systemctl --user start "${names[@]}" \
        || warn "could not start ${names[*]}; the shell keeps its own menu daemon until your next login"
}
