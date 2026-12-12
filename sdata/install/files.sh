# shellcheck shell=bash
# Sourced by ./setup. Copies dots/ into $HOME.
#
# Three classes of destination:
#   sync   - tree owned by this repo; rsync --delete, so a file removed upstream
#            also leaves the user's copy (hypr/hyprland, quickshell)
#   merge  - tree shared with the user; copy in, never delete
#   keep   - user override slots; written only when absent, never clobbered
#
# Everything written is appended to the manifest, so `setup uninstall` removes
# exactly what was added.

# Override slots. Shipping them is how the user learns they exist; rewriting them on
# the next update throws away their config. The EasyEffects db is state the app
# rewrites on every quit, so it is seeded once - writing it again reverts whatever
# chain the user built and resets their device selection.
readonly KEEP_PATHS=(
    ".config/autostart/geoclue-demo-agent.desktop"
    ".config/autostart/nm-applet.desktop"
    ".config/autostart/org.kde.kdeconnect.daemon.desktop"
    ".config/easyeffects/db/easyeffectsrc"
    ".config/hypr/custom/env.lua"
    ".config/hypr/custom/execs.lua"
    ".config/hypr/custom/general.lua"
    ".config/hypr/custom/keybinds.lua"
    ".config/hypr/custom/rules.lua"
    ".config/hypr/custom/variables.lua"
    ".config/wezterm/wezterm.lua"
)

# Repo-owned: safe to mirror exactly, including deletions.
readonly SYNC_DIRS=(
    ".config/hypr/hyprland"
    ".config/hypr/hyprlock"
    ".config/quickshell/koompi"
    ".config/quickshell/koompi-quicklook"
)

# shell-written state inside a sync dir: left alone once present, the shipped stub only where missing
readonly SYNC_KEEP_PATHS=(
    ".config/hypr/hyprland/shellOverrides/main.lua"
)

# Older configs could persist both workspace flags as true, and the bar's number
# branch wins that conflict, so app icons disappear even after a corrected default
# ships. Fix the legacy state once, then leave the setting user-owned.
migrate_workspace_app_icons() {
    local config="${XDG_CONFIG_HOME}/koompi/config.json"
    local marker="${KOOMPI_STATE_DIR}/migrations/workspace-app-icons-v1"

    [[ -e "$marker" ]] && return 0

    if [[ ! -e "$config" ]]; then
        info "new config will use workspace app icons"
        if [[ "$DRY_RUN" != true ]]; then
            mkdir -p "$(dirname "$marker")"
            : > "$marker"
        fi
        return 0
    fi

    if ! have jq; then
        warn "jq is unavailable; cannot check the legacy workspace icon setting"
        return 0
    fi
    if ! jq -e . "$config" >/dev/null 2>&1; then
        warn "$config is not valid JSON; leaving it untouched"
        return 0
    fi

    if jq -e '
        .bar.workspaces.showAppIcons == true
        and .bar.workspaces.alwaysShowNumbers == true
    ' "$config" >/dev/null; then
        info "migrating the legacy workspace-number setting so app icons remain visible"
        if [[ "$DRY_RUN" == true ]]; then
            return 0
        fi

        local backup_dir tmp
        backup_dir="${BACKUP_ROOT}/$(date +%Y%m%d-%H%M%S)"
        mkdir -p "$backup_dir/.config/koompi"
        cp -a "$config" "$backup_dir/.config/koompi/config.json" \
            || { err "could not back up $config"; return 1; }

        tmp="$(mktemp "${config}.tmp.XXXXXX")"
        if ! jq '.bar.workspaces.alwaysShowNumbers = false' "$config" > "$tmp"; then
            rm -f "$tmp"
            err "could not migrate $config"
            return 1
        fi
        chmod --reference="$config" "$tmp"
        mv -f "$tmp" "$config"
        ok "workspace app icons restored; backup saved under $backup_dir"
    fi

    if [[ "$DRY_RUN" != true ]]; then
        mkdir -p "$(dirname "$marker")"
        : > "$marker"
    fi
}

# Copy aside every path in $HOME this install is about to change. Driven off dots/,
# so it can neither miss a file we install nor hoard files we do not touch.
#
# The comparison is what keeps re-running cheap: without it an update that changes
# three files copies the whole tree into a fresh timestamped directory. A file that
# already matches what we are about to write cannot be lost by writing it.
backup_existing() {
    local root="${1:-$REPO_ROOT}"
    local backup_dir count=0 skipped=0 rel target source keep
    backup_dir="${BACKUP_ROOT}/$(date +%Y%m%d-%H%M%S)"

    while IFS= read -r -d '' rel; do
        target="$HOME/$rel"
        [[ -e "$target" || -L "$target" ]] || continue

        # Override slots are preserved rather than written, so there is nothing
        # to protect them from.
        for keep in "${KEEP_PATHS[@]}"; do
            [[ "$rel" == "$keep" ]] && continue 2
        done
        for keep in "${SYNC_KEEP_PATHS[@]}"; do
            [[ "$rel" == "$keep" ]] && continue 2
        done

        source="$root/dots/$rel"
        if cmp -s -- "$source" "$target"; then
            skipped=$((skipped + 1))
            continue
        fi

        if [[ "$DRY_RUN" != true ]]; then
            mkdir -p "$backup_dir/$(dirname "$rel")"
            cp -a "$target" "$backup_dir/$rel" || { err "backup failed for ~/$rel"; return 1; }
        fi
        count=$((count + 1))
    done < <(cd "$root/dots" && find . \( -type f -o -type l \) -printf '%P\0')

    if (( count > 0 )); then
        ok "backed up ${count} file(s) this run will change, to ${backup_dir}"
        (( skipped > 0 )) && info "${skipped} already matched and needed no copy"
    elif (( skipped > 0 )); then
        ok "config already matches; nothing to back up"
    else
        info "nothing to back up (no KOOMPI config present yet)"
    fi
}

# rsync, recording every path it actually wrote into the manifest.
#
# rsync used to run inside a process substitution, which threw its exit status
# away: a partial sync (disk full, permission, dropped tree) still ended with
# "config files installed" and a manifest claiming every printed path was
# written - so uninstall would later delete files that were never replaced.
# The listing is captured to a file instead, the status checked, and the
# manifest touched only after a clean run; install_files fails otherwise.
sync_tree() {
    local src="$1" dest="$2"
    shift 2
    run mkdir -p "$dest"
    if [[ "$DRY_RUN" == true ]]; then
        printf '%s     $ rsync -a %s %s/ %s/%s\n' "${C_DIM}" "$*" "$src" "$dest" "${C_RST}"
        return 0
    fi
    local listing status=0 rel
    listing="$(mktemp "${TMPDIR:-/tmp}/koompi-rsync.XXXXXX")"
    rsync -a "$@" --out-format='%n' "$src"/ "$dest"/ > "$listing" || status=$?
    if (( status != 0 )); then
        rm -f "$listing"
        err "rsync failed for $src -> $dest (exit $status)"
        return 1
    fi
    while IFS= read -r rel; do
        [[ -n "$rel" && "$rel" != "./" ]] || continue
        manifest_add "${dest%/}/${rel%/}"
    done < "$listing"
    rm -f "$listing"
    return 0
}

# $1: the tree to install from, the checkout by default; going back passes a worktree of an older commit.
# $2...: more rsync options.
install_files() {
    local root="${1:-$REPO_ROOT}"
    step "Installing config files"

    local d
    for d in "$XDG_BIN_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"; do
        [[ -d "$d" ]] || run mkdir -p "$d"
    done

    migrate_workspace_app_icons

    if [[ "$SKIP_BACKUP" != true ]]; then
        backup_existing "$root"
    else
        warn "--no-backup given; existing config will be overwritten with no copy kept"
    fi

    # Pull in the rounded-polygon submodule; the shell fails to load without it.
    # going back fills its worktree's submodules from the checkout itself, with no network
    if [[ "$root" == "$REPO_ROOT" && -f "$REPO_ROOT/.gitmodules" ]] && ! [[ -e "$REPO_ROOT/dots/.config/quickshell/koompi/modules/common/widgets/shapes/material-shapes.js" ]]; then
        run git -C "$REPO_ROOT" submodule update --init --recursive
    fi

    # Preserve user override slots across the sync by staging a copy of dots/
    # with the already-present ones removed.
    local stage
    stage="$(mktemp -d)"
    run cp -a "$root/dots/." "$stage/"
    local rel
    for rel in "${KEEP_PATHS[@]}"; do
        if [[ -e "$HOME/$rel" ]]; then
            info "keeping your $rel"
            run rm -f "$stage/$rel"
        fi
    done

    # Build artefacts and caches must never reach $HOME.
    local -a excludes=(
        --exclude='.git' --exclude='.gitignore' --exclude='.claude'
        --exclude='zig-out' --exclude='.zig-cache' --exclude='__pycache__'
        --exclude='*.pyc' --exclude='.qmlls.ini' "${@:2}"
    )

    # A failed sync must stop the install with the stage cleaned up: carrying
    # on would reload a half-old desktop and describe it as fresh.
    local path
    local -a kept
    for rel in "${SYNC_DIRS[@]}"; do
        [[ -d "$stage/$rel" ]] || continue
        kept=()
        for path in "${SYNC_KEEP_PATHS[@]}"; do
            [[ "$path" == "$rel"/* && -e "$HOME/$path" ]] || continue
            info "keeping your $path"
            kept+=("--exclude=/${path#"$rel"/}")
        done
        info "sync  ~/$rel"
        sync_tree "$stage/$rel" "$HOME/$rel" --delete "${kept[@]}" "${excludes[@]}" \
            || { run rm -rf "$stage"; return 1; }
        run rm -rf "$stage/$rel"
    done

    info "merge ~/.config"
    sync_tree "$stage/.config" "$XDG_CONFIG_HOME" "${excludes[@]}" \
        || { run rm -rf "$stage"; return 1; }
    info "merge ~/.local/share"
    sync_tree "$stage/.local/share" "$XDG_DATA_HOME" "${excludes[@]}" \
        || { run rm -rf "$stage"; return 1; }
    info "merge ~/.local/bin"
    sync_tree "$stage/.local/bin" "$XDG_BIN_HOME" "${excludes[@]}" \
        || { run rm -rf "$stage"; return 1; }

    run rm -rf "$stage"

    install_wallpapers "$root" || return 1
    install_session_entry
    install_agent_skills
    manifest_finalize
    ok "config files installed"
}

# The picker's folder, as Qt finds it: xdg-user-dir answers $HOME when PICTURES is unset.
pictures_dir() {
    local d
    d="$(xdg-user-dir PICTURES 2>/dev/null)" || d=""
    [[ -n "$d" && "${d%/}" != "${HOME%/}" ]] || d="$HOME/Pictures"
    printf '%s\n' "$d"
}

# Each shipped wallpaper is copied into the picker's folder once, so one the user
# deleted stays deleted and a file of theirs by the same name is never replaced.
install_wallpapers() {
    local src="$1/wallpapers" placed="$KOOMPI_STATE_DIR/wallpapers-placed"
    local dest f name added=0
    compgen -G "$src/*.jpg" > /dev/null || return 0
    dest="$(pictures_dir)/Wallpapers"
    [[ "$DRY_RUN" == true ]] && { info "would copy new wallpapers into $dest"; return 0; }
    mkdir -p "$dest" "$KOOMPI_STATE_DIR" || { err "cannot create $dest"; return 1; }
    for f in "$src"/*.jpg; do
        name="${f##*/}"
        [[ -f "$placed" ]] && grep -qxF -- "$name" "$placed" && continue
        if [[ ! -e "$dest/$name" ]]; then
            cp -- "$f" "$dest/$name" || { err "cannot copy $name into $dest"; return 1; }
            manifest_add "$dest/$name"
            added=$((added + 1))
        fi
        printf '%s\n' "$name" >> "$placed"
    done
    (( added > 0 )) && info "${added} new wallpaper(s) in $dest"
    return 0
}

# Symlink docs/agents into every agent harness's skills dir this machine has, so an
# agent session picks up koompi's own working conventions without being told. Only
# acts where the harness itself is already present (the parent dir exists); this
# never creates a harness's config tree, only extends one that's already there.
install_agent_skills() {
    local skills_dir target
    for skills_dir in "$HOME/.claude/skills" "$HOME/.codex/skills" "$HOME/.pi/agent/skills"; do
        [[ -d "$(dirname "$skills_dir")" ]] || continue
        target="$skills_dir/koompi"
        info "linking $target -> $REPO_ROOT/docs/agents"
        run mkdir -p "$skills_dir"
        run ln -sfn "$REPO_ROOT/docs/agents" "$target"
        manifest_add "$target"
    done
}

# The shipped entries point at /usr/bin/koompi-session, where the Arch package puts
# it. A user-level install has no such file, so the Exec is rewritten to the copy
# that exists. Absolute path required: $HOME is not expanded in a desktop entry.
install_session_entry() {
    install_one_session_entry koompi-session "${XDG_DATA_HOME}/wayland-sessions/koompi.desktop"
}

install_one_session_entry() {
    local launcher="$1" entry="$2"
    [[ -f "$entry" ]] || return 0
    if [[ -x "/usr/bin/$launcher" ]]; then
        info "system $launcher present, leaving session entry pointing at it"
        return 0
    fi
    info "pointing the session entry at ${XDG_BIN_HOME}/$launcher"
    if [[ "$DRY_RUN" == true ]]; then return 0; fi
    local tmp
    tmp="$(mktemp)"
    sed "s|^Exec=/usr/bin/${launcher}$|Exec=${XDG_BIN_HOME}/${launcher}|" "$entry" > "$tmp"
    grep -q "^Exec=${XDG_BIN_HOME}/${launcher}$" "$tmp" \
        || { rm -f "$tmp"; die "failed to rewrite Exec= in $entry"; }
    mv -f "$tmp" "$entry"
    chmod 644 "$entry"
}
