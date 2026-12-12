# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
# Sourced by sdata/install/setups.sh. The appmenu plugin: plugins/koompi-appmenu/, C++ against Hyprland.

# Chrome and Electron apps hand their menus to the bar only through this plugin. Built into the
# user's own lib dir, so no sudo; execs.lua loads it at the next login, and only while it was
# built for the Hyprland running. Without a compiler the bar shows those apps' names only.
setup_appmenu_plugin() {
    step "Menus for Chrome and Electron apps"
    local src="$REPO_ROOT/plugins/koompi-appmenu"
    local dir="$HOME/.local/lib/koompi/hyprland"
    [[ -x "$src/rebuild" ]] || { warn "plugins/koompi-appmenu not found, skipping; Chrome and Electron apps show no menus"; return 0; }
    # the script never fails; what it built is read back from its note
    run env KOOMPI_APPMENU_SRC="$src" KOOMPI_APPMENU_DIR="$dir" "$src/rebuild"
    [[ "$DRY_RUN" == true ]] && return 0
    if [[ -f "$dir/koompi-appmenu.so" && "$(cat "$dir/koompi-appmenu.hyprland" 2>/dev/null)" == "$(pkg-config --modversion hyprland 2>/dev/null)" ]]; then
        manifest_add "$dir/koompi-appmenu.so"
        manifest_add "$dir/koompi-appmenu.hyprland"
        ok "appmenu plugin built; Chrome and Electron apps started after the next login show their menus"
    else
        warn "the appmenu plugin was not built: Chrome and Electron apps show no menus in the bar."
        warn "Install gcc, make and pkgconf (pacman -S base-devel), then re-run: ./setup install --only-setups"
    fi
}
