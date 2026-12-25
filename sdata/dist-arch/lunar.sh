# shellcheck shell=bash
# Sourced by install-apps.sh and sdata/install/update.sh. Files, KOOMPI's fork of Lunar.
# Needs sdata/lib/arch.sh.

# Installs Files, or brings it to the pinned commit. Only the first install makes it what folders and
# "Show in folder" open: a later choice of the user's stays. Dolphin stays installed either way.
install_lunar() {
    if pacman -Q koompi-lunar >/dev/null 2>&1; then
        arch_install_pkgbuild koompi-lunar
        return
    fi
    confirm "Install Files? (KOOMPI's file manager, built here from source; Super+E and folders open it, Dolphin stays)" || return 0
    arch_install_pkgbuild koompi-lunar || return 1
    # on a new machine the apps come before the config files, and xdg-mime cannot make the folder it writes to
    run mkdir -p "$XDG_CONFIG_HOME"
    run xdg-mime default lunar.desktop inode/directory
    [[ "$DRY_RUN" == true ]] && return 0

    # Dolphin's package owns this bus name in /usr/share; the user's own file goes first. It falls back to Dolphin, so
    # removing the package does not leave browsers with a "Show in folder" that does nothing.
    local bus="$XDG_DATA_HOME/dbus-1/services/org.freedesktop.FileManager1.service"
    [[ -e "$bus" ]] && return 0
    mkdir -p "${bus%/*}"
    cat > "$bus" <<'EOF'
[D-BUS Service]
Name=org.freedesktop.FileManager1
Exec=/bin/sh -c "[ -x /usr/bin/lunar ] && exec /usr/bin/lunar --service; exec /usr/bin/dolphin --daemon"
EOF
}
