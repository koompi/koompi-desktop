# shellcheck shell=bash
# Sourced by ./setup. `update` for a machine that already runs KOOMPI.
#
# Not a synonym for `install`: it pulls the checkout first, does not ask about the
# application set again, and reloads the running session at the end instead of
# telling you to log out. Everything it calls is idempotent.

# Installed machines follow main. They used to follow prod-hd, a release line
# fast-forwarded from main, so prod-hd's history is a prefix of main's and a
# checkout still on it moves to main without losing anything.
RETIRED_BRANCH='prod-hd'

origin_is_koompi() {
    local url
    url="$(git -C "$REPO_ROOT" remote get-url origin 2>/dev/null)" || return 1
    # Every slug this repo has ever carried: koompi/desktop is what machines
    # installed before the 2026-08-26 renames still have as origin, and the
    # koompi-hd spelling covers clones made during the one-day window. A false
    # negative here would leave a machine stranded on the retired prod-hd.
    [[ "$url" =~ [:/]koompi/(desktop|koompi-hd|koompi-desktop)(\.git)?/?$ ]]
}

# managed = the checkout this machine updates from, carrying nothing of its own.
# anything else is a tree somebody works in; hijacking its branch is worse than
# doing nothing, so it is left where it is and told why. always returns 0: a
# checkout that cannot move is still one to pull.
leave_retired_branch() {
    local branch="$1"
    local main_refspec="+refs/heads/main:refs/remotes/origin/main"

    # a checkout already on main can still carry the prod-hd refspec an older
    # update added, and that refspec fails every fetch once prod-hd is gone
    if [[ "$branch" != "$RETIRED_BRANCH" ]]; then
        if origin_is_koompi && git -C "$REPO_ROOT" config --get-all remote.origin.fetch 2>/dev/null \
                | grep -qF "refs/heads/$RETIRED_BRANCH:"; then
            try git -C "$REPO_ROOT" config --unset-all remote.origin.fetch "refs/heads/$RETIRED_BRANCH:" \
                || warn "could not drop the $RETIRED_BRANCH refspec; fetches fail once it is gone upstream"
        fi
        return 0
    fi

    if ! origin_is_koompi; then
        info "origin is not the KOOMPI repo: leaving this checkout on '$branch'"
        return 0
    fi
    if [[ "$DRY_RUN" == true ]]; then
        info "(dry run: this checkout would move from '$branch' to main)"
        return 0
    fi

    # install.sh used to clone --depth 1 --branch prod-hd: its only refspec names
    # prod-hd, and once that branch is gone upstream every fetch fails on it
    try git -C "$REPO_ROOT" fetch --quiet origin "$main_refspec" \
        || { warn "could not fetch main; staying on '$branch'"; return 0; }
    # a shallow graft hides whether prod-hd is in main's history
    if [[ "$(git -C "$REPO_ROOT" rev-parse --is-shallow-repository 2>/dev/null)" == true ]]; then
        try git -C "$REPO_ROOT" fetch --quiet --unshallow origin "$main_refspec" \
            || { warn "could not deepen this shallow checkout; staying on '$branch'"; return 0; }
    fi
    if ! git -C "$REPO_ROOT" merge-base --is-ancestor HEAD refs/remotes/origin/main 2>/dev/null; then
        info "'$branch' carries commits main does not have: leaving this checkout on it"
        return 0
    fi

    # checkout -B resets a local main, so one with commits of its own stays put
    if git -C "$REPO_ROOT" rev-parse --verify --quiet refs/heads/main >/dev/null \
            && ! git -C "$REPO_ROOT" merge-base --is-ancestor refs/heads/main refs/remotes/origin/main 2>/dev/null; then
        info "the local 'main' here carries commits upstream does not have: leaving this checkout on '$branch'"
        return 0
    fi

    try git -C "$REPO_ROOT" config --replace-all remote.origin.fetch "$main_refspec" \
        || { warn "could not point this checkout at main; staying on '$branch'"; return 0; }
    try git -C "$REPO_ROOT" checkout -q -B main --track origin/main \
        || { warn "could not check out main; staying on '$branch'"; return 0; }
    git -C "$REPO_ROOT" branch -q -D "$RETIRED_BRANCH" \
        || warn "moved to main, but could not delete the local '$RETIRED_BRANCH'"
    ok "moved from '$branch' to main, the line KOOMPI installs follow"
    return 0
}

# true when this run left HEAD somewhere other than where it found it
PULL_MOVED=false

# A pull that would clobber local edits is the one thing an updater must never
# do quietly: the hypr/custom slots exist precisely so people edit this tree.
update_pull() {
    step "Updating the checkout"
    PULL_MOVED=false

    if ! have git || [[ ! -d "$REPO_ROOT/.git" ]]; then
        info "not a git checkout; updating from the files already here"
        return 0
    fi

    local branch
    branch="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null)" || branch=''
    if [[ -z "$branch" || "$branch" == HEAD ]]; then
        warn "detached HEAD; not pulling. Check out a branch to track upstream."
        return 0
    fi

    # tracked files only: an untracked one cannot be lost, since pull --ff-only refuses to overwrite it
    if [[ -n "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=no)" ]]; then
        warn "the checkout has uncommitted changes, so pulling could lose them"
        info "commit or stash them, then re-run; installing from the tree as it stands"
        return 0
    fi

    local entry_head
    entry_head="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    leave_retired_branch "$branch"

    local before after pulled=false skipped=false reply
    before="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    # Not routed through run(): its skip answer returns 0, which used to fall
    # through to a before/after comparison that reported "already up to date"
    # for an update that never pulled. The pull's real outcome is tracked here
    # and reported as what it is.
    printf '%s     $ %s%s\n' "${C_DIM}" "git -C \"$REPO_ROOT\" pull --ff-only" "${C_RST}"
    if [[ "$DRY_RUN" == true ]]; then
        printf '  (dry run: nothing is pulled)\n'
        return 0
    fi
    until git -C "$REPO_ROOT" pull --ff-only; do
        err "command failed: git pull"
        if [[ "$ASSUME_YES" == true ]]; then
            die "aborting (--yes means no interactive recovery)"
        fi
        read -rp "  [r]etry / [s]kip / [a]bort (default abort): " reply
        case "$reply" in
            r|R) continue ;;
            s|S) warn "skipped: git pull"; skipped=true; break ;;
            *)   die "aborted" ;;
        esac
    done

    if [[ "$skipped" != true ]]; then
        pulled=true
        run git -C "$REPO_ROOT" submodule update --init --recursive
    fi
    after="$(git -C "$REPO_ROOT" rev-parse HEAD)"
    [[ "$after" != "$entry_head" ]] && PULL_MOVED=true

    if [[ "$pulled" != true ]]; then
        warn "not pulled; installing from the tree as it stands (${before:0:8})"
    elif [[ "$before" == "$after" ]]; then
        ok "already up to date at ${before:0:8}"
    else
        ok "updated ${before:0:8} -> ${after:0:8}"
        info "$(git -C "$REPO_ROOT" log --oneline "$before..$after" | wc -l) new commit(s)"
    fi
}

# bash parsed every installer function before the pull, so without this an
# update runs the logic the user already had and any change to it lands one
# update late (J49 F1: the sysctl fix needed two consecutive updates). Re-exec
# once from the tree just pulled; KOOMPI_UPDATE_REEXEC makes it at most once.
rerun_from_pulled_tree() {
    local pre_defaults="$1"
    local -a again=()

    [[ "$PULL_MOVED" == true ]] || return 0
    if [[ "${KOOMPI_UPDATE_REEXEC:-}" == 1 ]]; then
        info "the checkout moved again; continuing with the code already loaded"
        return 0
    fi
    if [[ ! -x "$REPO_ROOT/setup" ]]; then
        warn "no runnable setup in the pulled tree; continuing with the code already loaded"
        return 0
    fi

    # rebuilt from what setup parsed, not from "$@": run_update never sees argv.
    # tests/test_update_follow_main.sh fails if setup grows an option this drops.
    [[ "$DO_DEPS"     == true ]] || again+=(--no-deps)
    [[ "$DO_APPS"     == true ]] || again+=(--no-apps)
    [[ "$DO_SETUPS"   == true ]] || again+=(--no-setups)
    [[ "$DO_FILES"    == true ]] || again+=(--no-files)
    [[ "$SKIP_BACKUP" == true ]] && again+=(--no-backup)
    [[ "$ASSUME_YES"  == true ]] && again+=(--yes)
    [[ "$DRY_RUN"     == true ]] && again+=(--dry-run)

    export KOOMPI_UPDATE_REEXEC=1
    # the pre-pull dump is the only record of what the user was running; without
    # it the child would diff the pulled tree against itself and migrate nothing
    [[ -n "$pre_defaults" ]] && export KOOMPI_UPDATE_PRE_DEFAULTS="$pre_defaults"
    info "the checkout moved; re-running this update from the tree it just pulled"
    exec "$REPO_ROOT/setup" update "${again[@]}"
}

# The update engine shipped with this checkout: it owns the defaults dump and
# the three-way config merge, so both routes (this one and packaged koompi
# update) run identical logic from one installed place.
UPDATE_TOOL="$REPO_ROOT/dots/.local/share/koompi/libexec/update"

# Defaults migration for the from-git route. Old = this checkout BEFORE the
# pull, which is exactly what every installed copy was last written against;
# new = the same tree now. Dumps run through libexec/update; on any failure to
# obtain either side we skip loudly rather than guess.
migrate_config_defaults() {
    local pre_dump="$1"
    local post_dump

    if [[ ! -x "$UPDATE_TOOL" ]]; then
        warn "no update engine at $UPDATE_TOOL; skipping the config merge rather than guessing"
        return 1
    fi
    if [[ ! -s "$pre_dump" ]]; then
        warn "old defaults were not captured before the pull; skipping the config merge rather than guessing"
        return 1
    fi

    # The engine prints its own "Migrating config defaults" step.
    post_dump="$(mktemp "${TMPDIR:-/tmp}/koompi-post.XXXXXX")"
    if ! "$UPDATE_TOOL" dump-defaults "$REPO_ROOT/dots/.config/quickshell/koompi" "$post_dump"; then
        rm -f "$post_dump"
        warn "new defaults could not be dumped; skipping the config merge rather than guessing"
        return 1
    fi

    KOOMPI_UPDATE_DRY_RUN="$DRY_RUN" "$UPDATE_TOOL" apply-defaults-migration \
        "$pre_dump" "$post_dump" true || { rm -f "$post_dump"; return 1; }

    # Baseline for the next update, whichever route it takes.
    if [[ "$DRY_RUN" != true ]]; then
        mkdir -p "$KOOMPI_STATE_DIR"
        cp -a -- "$post_dump" "${KOOMPI_STATE_DIR}/config-defaults.json.tmp" \
            && mv -f -- "${KOOMPI_STATE_DIR}/config-defaults.json.tmp" \
                        "${KOOMPI_STATE_DIR}/config-defaults.json"
    fi
    rm -f "$post_dump"
}

# The defaults the user runs now, before the checkout moves: the checkout's own,
# unless the files in $HOME came from another commit (a go-back, or commits made
# since the last update), where the snapshot the last update saved is the truth.
PRE_DEFAULTS=''
capture_pre_defaults() {
    local installed head
    PRE_DEFAULTS=''
    if [[ -s "${KOOMPI_UPDATE_PRE_DEFAULTS:-}" ]]; then
        PRE_DEFAULTS="$KOOMPI_UPDATE_PRE_DEFAULTS"
        return 0
    fi
    installed="$(state_read "$INSTALLED_COMMIT_FILE")"
    head="$(clean_head)"
    if [[ -n "$installed" && -n "$head" && "$installed" != "$head" && -s "${KOOMPI_STATE_DIR}/config-defaults.json" ]]; then
        PRE_DEFAULTS="$(mktemp "${TMPDIR:-/tmp}/koompi-pre.XXXXXX")"
        cp -- "${KOOMPI_STATE_DIR}/config-defaults.json" "$PRE_DEFAULTS"
    elif have qs && [[ -x "$UPDATE_TOOL" ]]; then
        PRE_DEFAULTS="$(mktemp "${TMPDIR:-/tmp}/koompi-pre.XXXXXX")"
        "$UPDATE_TOOL" dump-defaults \
            "$REPO_ROOT/dots/.config/quickshell/koompi" "$PRE_DEFAULTS" \
            || { warn "could not dump the pre-update defaults"; rm -f "$PRE_DEFAULTS"; PRE_DEFAULTS=""; }
    elif [[ ! -x "$UPDATE_TOOL" ]]; then
        warn "no update engine at $UPDATE_TOOL; config default changes cannot be migrated this run"
    fi
}

# btrfs installs with snapper's root config, as the packaged route does; elsewhere
# koompi-snapshot says why there is nothing to take and exits 0
snapshot_before_update() {
    $DO_DEPS || $DO_SETUPS || return 0
    local snap="$REPO_ROOT/dots/.local/bin/koompi-snapshot"
    [[ -x "$snap" ]] || snap="$(command -v koompi-snapshot)" || return 0
    printf '%s     $ %s%s\n' "${C_DIM}" "koompi-snapshot --pre-update" "${C_RST}"
    [[ "$DRY_RUN" == true ]] && return 0
    "$snap" --pre-update && return 0
    [[ "$ASSUME_YES" == true ]] || die "no snapshot could be taken before this update; refusing to go on (run again with --yes to accept that)"
    warn "no snapshot was taken before this update; continuing (--yes)"
}

run_update() {
    step "KOOMPI Desktop update"
    detect_distro
    # The application set is not offered on an update at all.
    require_arch

    capture_pre_defaults
    local pre_defaults="$PRE_DEFAULTS"

    update_pull
    rerun_from_pulled_tree "$pre_defaults"

    if $DO_DEPS || $DO_SETUPS; then
        sudo_start
        trap 'sudo_stop' EXIT INT TERM
    fi
    snapshot_before_update

    # Dependencies, because an update can introduce a new one, and the recipe
    # already skips everything that is satisfied. Stopping here on failure is
    # the point: the rest of an update copies config that expects the packages
    # this step was meant to provide.
    if $DO_DEPS; then
        install_deps || die "dependency installation failed; not continuing"
    fi

    # The application set is NOT re-offered. Someone updating has already
    # answered that question, and an updater that keeps proposing to install
    # apps you declined is an updater people stop running. `./setup install
    # --only-apps` is still there for anyone who changes their mind.
    # An app that follows its maker's releases is different: one already
    # installed is kept current (Infinitary, sdata/dist-arch/infinitary.sh).
    if $DO_APPS && pacman -Qq infinitary-bin >/dev/null 2>&1; then
        # shellcheck source=sdata/dist-arch/infinitary.sh
        source "$REPO_ROOT/sdata/dist-arch/infinitary.sh"
        install_infinitary || err "Infinitary was not updated; the rest of the update goes on"
    fi
    # Files too, to the commit this release pins
    if $DO_APPS && pacman -Qq koompi-lunar >/dev/null 2>&1; then
        # shellcheck source=sdata/lib/arch.sh
        source "$REPO_ROOT/sdata/lib/arch.sh"
        # shellcheck source=sdata/dist-arch/lunar.sh
        source "$REPO_ROOT/sdata/dist-arch/lunar.sh"
        install_lunar || err "Files was not updated; the rest of the update goes on"
    fi

    $DO_SETUPS && run_setups
    local held=false
    note_hypr_errors_before_update
    if $DO_FILES && update_held; then
        held=true
    elif $DO_FILES; then
        save_configs_before_update
        install_files || die "config file installation failed; not continuing"
        state_write "$INSTALLED_COMMIT_FILE" "$(clean_head)"
    fi
    # its units ship from dots/, must exist before enabling
    $DO_SETUPS && setup_services

    $held || migrate_config_defaults "$pre_defaults"   # held: nothing installed, so the baseline stays
    [[ -n "$pre_defaults" ]] && rm -f "$pre_defaults"

    record_repo_path

    sudo_stop
    trap - EXIT INT TERM

    reload_session
    post_update_check || die "the update did not start cleanly; see above"

    step "Done"
    cat <<EOF
  KOOMPI is up to date.
  Your ${C_BOLD}~/.config/hypr/custom/${C_RST} overrides were left untouched.
EOF
}
