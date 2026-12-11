# shellcheck shell=bash
# Sourced by ./setup. The check after an update, and going back when it fails.
#
# A broken desktop after an update on the git route is almost always in dots/: a
# Hyprland config error, or a shell that does not come up. So the check asks
# Hyprland for its config errors and the shell for an IPC answer, and going back
# reinstalls the desktop's files from the last commit that passed it.
# Packages and the steps that needed sudo are not undone.
#
# State, in ~/.local/state/koompi:
#   installed-commit       the commit the files in $HOME came from; absent after
#                          an install from a tree with uncommitted changes
#   last-good-commit       the last installed commit whose check passed
#   previous-good-commit   the one before it, which --back uses when the commit
#                          installed now is the last good one
#   held-commit            the commit that failed; not installed while HEAD is it
#   before-update/         config.json and config-defaults.json as they were
#                          before the last update that installed files
#   hypr-errors-before-update  Hyprland's config errors before the last update

INSTALLED_COMMIT_FILE="${KOOMPI_STATE_DIR}/installed-commit"
GOOD_COMMIT_FILE="${KOOMPI_STATE_DIR}/last-good-commit"
PREVIOUS_GOOD_FILE="${KOOMPI_STATE_DIR}/previous-good-commit"
HELD_COMMIT_FILE="${KOOMPI_STATE_DIR}/held-commit"
SAVED_CONFIG_DIR="${KOOMPI_STATE_DIR}/before-update"
HYPR_ERRORS_FILE="${KOOMPI_STATE_DIR}/hypr-errors-before-update"
GOBACK_TREE=''

state_read() {
    local value=''
    [[ -s "$1" ]] && read -r value < "$1"
    [[ "$value" =~ ^[0-9a-f]{40,64}$ ]] && printf '%s\n' "$value"
    return 0
}

state_write() {
    [[ "$DRY_RUN" == true ]] && return 0
    if [[ -z "$2" ]]; then rm -f -- "$1"; return 0; fi
    mkdir -p -- "$(dirname -- "$1")"
    printf '%s\n' "$2" > "$1.tmp" && mv -f -- "$1.tmp" "$1"
}

# the checkout's commit, or nothing when its files have uncommitted changes and so match no commit
clean_head() {
    have git && [[ -e "$REPO_ROOT/.git" ]] || return 0
    [[ -z "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=no 2>/dev/null)" ]] || return 0
    git -C "$REPO_ROOT" rev-parse --verify --quiet 'HEAD^{commit}' 2>/dev/null
    return 0
}

# true when this update must not install the checkout's files
update_held() {
    local held head
    held="$(state_read "$HELD_COMMIT_FILE")"
    [[ -n "$held" ]] || return 1
    head="$(clean_head)"
    [[ -n "$head" ]] || return 1
    if [[ "$head" == "$held" ]]; then
        warn "not installing ${held:0:8}: the desktop went back from it, so updates skip it until the checkout moves past it"
        return 0
    fi
    state_write "$HELD_COMMIT_FILE" ''
    info "the checkout has moved past ${held:0:8}, so updates install again"
    return 1
}

# the defaults migration rewrites both after install_files, outside backup_existing
save_configs_before_update() {
    [[ "$DRY_RUN" == true ]] && return 0
    local file
    rm -rf -- "$SAVED_CONFIG_DIR"
    mkdir -p -- "$SAVED_CONFIG_DIR"
    for file in "${XDG_CONFIG_HOME}/koompi/config.json" "${KOOMPI_STATE_DIR}/config-defaults.json"; do
        [[ -f "$file" ]] && cp -a -- "$file" "$SAVED_CONFIG_DIR/"
    done
    return 0
}

# an error Hyprland already had, such as one in the user's own hypr/custom, is not the update's doing
note_hypr_errors_before_update() {
    [[ "$DRY_RUN" == true ]] && return 0
    rm -f -- "$HYPR_ERRORS_FILE"
    have hyprctl && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || return 0
    mkdir -p -- "$KOOMPI_STATE_DIR"
    timeout 10 hyprctl configerrors -j > "$HYPR_ERRORS_FILE" 2>/dev/null || rm -f -- "$HYPR_ERRORS_FILE"
    return 0
}

restore_saved_configs() {
    if [[ ! -d "$SAVED_CONFIG_DIR" ]]; then
        info "no settings were saved before the last update; yours stay as they are"
        return 0
    fi
    local saved
    for saved in config.json config-defaults.json; do
        [[ -f "$SAVED_CONFIG_DIR/$saved" ]] || continue
        if [[ "$saved" == config.json ]]; then
            mkdir -p -- "${XDG_CONFIG_HOME}/koompi"
            cp -a -- "$SAVED_CONFIG_DIR/$saved" "${XDG_CONFIG_HOME}/koompi/config.json"
        else
            cp -a -- "$SAVED_CONFIG_DIR/$saved" "${KOOMPI_STATE_DIR}/config-defaults.json"
        fi
    done
    rm -rf -- "$SAVED_CONFIG_DIR"
    ok "settings put back as they were before the update"
}

# 0 healthy, 1 a fault (said on stdout), 2 cannot tell
desktop_health() {
    local out now first
    out="$(timeout 10 hyprctl configerrors -j 2>/dev/null)" || return 2
    now="$(tr -d '[:space:]' <<< "$out")"
    first="$out"
    have jq && first="$(jq -r '[.[] | select(. != "")][0] // empty' <<< "$out" 2>/dev/null | head -n 3)"
    if [[ "$now" != '[""]' && "$now" != '[]' ]]; then
        if [[ "$now" != "$(tr -d '[:space:]' < "$HYPR_ERRORS_FILE" 2>/dev/null)" ]]; then
            printf 'Hyprland reports a config error: %s\n' "${first:-$out}"
            return 1
        fi
        warn "Hyprland had this config error before the update too, so it is not counted against it: ${first:-$out}"
    fi
    have qs || return 2
    shell_answers && return 0
    printf 'the shell did not answer within %ss\n' "${KOOMPI_POSTCHECK_WAIT:-30}"
    return 1
}

# a read-only call on the notification service, which the notice also needs
shell_answers() {
    local limit="${KOOMPI_POSTCHECK_WAIT:-30}" waited=0 reply
    while :; do
        reply="$(timeout 5 qs -c koompi ipc call notifications silent status 2>/dev/null)"
        [[ "$reply" == on || "$reply" == off ]] && return 0
        (( waited >= limit )) && return 1
        sleep 1
        waited=$((waited + 1))
    done
}

record_good() {
    local installed good
    installed="$(state_read "$INSTALLED_COMMIT_FILE")"
    if [[ -z "$installed" ]]; then
        ok "the desktop came back; it was installed from uncommitted changes, so it is not recorded as a version to go back to"
        return 0
    fi
    good="$(state_read "$GOOD_COMMIT_FILE")"
    if [[ "$installed" != "$good" ]]; then
        state_write "$PREVIOUS_GOOD_FILE" "$good"
        state_write "$GOOD_COMMIT_FILE" "$installed"
    fi
    ok "the desktop came back; ${installed:0:8} is the version to go back to from now on"
}

# after the reload: on a fault, go back on its own, since a dead shell cannot ask
post_update_check() {
    [[ "$DRY_RUN" == true ]] && return 0
    [[ -z "${KOOMPI_SETUP_NO_RELOAD:-}" ]] || return 0
    if ! have hyprctl || [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        info "no Hyprland session to check, so this version is not recorded as good"
        return 0
    fi
    if session_locked; then
        info "the session is locked, so it is not checked and this version is not recorded as good"
        return 0
    fi
    step "Checking that the desktop came back"
    local why status=0
    why="$(desktop_health)" || status=$?
    case "$status" in
        0) record_good; return 0 ;;
        2) warn "could not ask Hyprland and the shell how they are, so this version is not recorded as good"; return 0 ;;
    esac
    err "the desktop did not start cleanly: $why"
    go_back auto || true
    return 1
}

# the commit's own submodules, from this checkout's copies, so going back needs no network
fill_submodules() {
    local commit="$1" tree="$2" path sha
    [[ -f "$tree/.gitmodules" ]] || return 0
    while read -r _ path; do
        sha="$(git -C "$REPO_ROOT" rev-parse --verify --quiet "$commit:$path" 2>/dev/null)" || continue
        mkdir -p -- "$tree/$path"
        git -C "$REPO_ROOT/$path" archive "$sha" 2>/dev/null | tar -x -C "$tree/$path" 2>/dev/null && continue
        if [[ "$sha" == "$(git -C "$REPO_ROOT" rev-parse --verify --quiet "HEAD:$path" 2>/dev/null)" ]] \
                && [[ -n "$(ls -A -- "$REPO_ROOT/$path" 2>/dev/null)" ]]; then
            cp -a -- "$REPO_ROOT/$path/." "$tree/$path/" && rm -rf -- "$tree/$path/.git" && continue
        fi
        err "could not get $path at ${sha:0:8} from this checkout"
        return 1
    done < <(git config -f "$tree/.gitmodules" --get-regexp '^submodule\..*\.path$')
}

remove_goback_tree() {
    [[ -n "$GOBACK_TREE" ]] || return 0
    git -C "$REPO_ROOT" worktree remove --force "$GOBACK_TREE/tree" >/dev/null 2>&1 \
        || { rm -rf -- "$GOBACK_TREE/tree"; git -C "$REPO_ROOT" worktree prune; }
    rm -rf -- "$GOBACK_TREE"
    GOBACK_TREE=''
}

# install_files from a detached worktree of the commit; never record_repo_path from it
install_commit_files() {
    local commit="$1" status=0
    GOBACK_TREE="$(mktemp -d "${TMPDIR:-/tmp}/koompi-back.XXXXXX")" || return 1
    trap 'remove_goback_tree' EXIT
    if ! git -c core.hooksPath=/dev/null -C "$REPO_ROOT" worktree add --quiet --detach "$GOBACK_TREE/tree" "$commit"; then
        rm -rf -- "$GOBACK_TREE"; GOBACK_TREE=''
        trap - EXIT
        return 1
    fi
    # rsync's quick check would keep a bad file of the same size written in the same second
    fill_submodules "$commit" "$GOBACK_TREE/tree" && install_files "$GOBACK_TREE/tree" --ignore-times || status=1
    remove_goback_tree
    trap - EXIT
    return "$status"
}

# which commit to go back to; says why and fails when there is none
goback_target() {
    local mode="$1" installed="$2" good target
    good="$(state_read "$GOOD_COMMIT_FILE")"
    if [[ -z "$good" ]]; then
        warn "no version is recorded as good yet, so there is nothing known to go back to; leaving the desktop as it is"
        return 1
    fi
    target="$good"
    if [[ "$installed" == "$good" ]]; then
        if [[ "$mode" == auto ]]; then
            warn "${good:0:8} is already the last good version, so the fault is not in the desktop's files; leaving it as it is"
            return 1
        fi
        target="$(state_read "$PREVIOUS_GOOD_FILE")"
        if [[ -z "$target" || "$target" == "$installed" ]]; then
            warn "the version installed now is the last good one, and none before it is recorded; leaving the desktop as it is"
            return 1
        fi
    fi
    if ! git -C "$REPO_ROOT" cat-file -e "${target}^{commit}" 2>/dev/null; then
        err "${target:0:8} is not in $REPO_ROOT any more, so the desktop cannot go back to it"
        return 1
    fi
    printf '%s\n' "$target"
}

# mode auto: after a failed check; mode hand: koompi update --back
go_back() {
    local mode="$1" installed target
    installed="$(state_read "$INSTALLED_COMMIT_FILE")"
    target="$(goback_target "$mode" "$installed")" || return 1
    step "Going back to ${target:0:8}"
    if [[ "$DRY_RUN" == true ]]; then
        info "would put back the files of ${target:0:8} and your settings from before the update${installed:+, and hold ${installed:0:8}}"
        return 0
    fi
    install_commit_files "$target" || { err "could not put back the files of ${target:0:8}"; return 1; }
    restore_saved_configs
    state_write "$INSTALLED_COMMIT_FILE" "$target"
    if [[ "$target" != "$(state_read "$GOOD_COMMIT_FILE")" ]]; then
        state_write "$GOOD_COMMIT_FILE" "$target"
        state_write "$PREVIOUS_GOOD_FILE" ''
    fi
    if [[ -n "$installed" && "$installed" != "$target" ]]; then
        state_write "$HELD_COMMIT_FILE" "$installed"
        info "updates skip ${installed:0:8} until the checkout moves past it"
    fi
    reload_session
    [[ "$mode" == auto ]] && tell_went_back
    ok "the desktop is back on ${target:0:8}; packages and the steps that needed sudo were not undone"
}

# one notice; the compositor draws it when the shell cannot
tell_went_back() {
    local title="The update did not start cleanly"
    local body="Your desktop went back to the version before. Updates skip that version until a newer one arrives."
    if have notify-send && shell_answers \
            && notify-send -a KOOMPI -u critical -i dialog-warning "$title" "$body" 2>/dev/null; then
        return 0
    fi
    hyprctl notify 0 60000 "rgb(ffaa00)" "$title. $body" >/dev/null 2>&1 || true
}

# koompi update --back
run_go_back() {
    step "Going back to the last good version"
    session_locked && die "the session is locked; unlock it and run this again"
    info "packages and the steps that needed sudo are not undone"
    go_back hand
}
