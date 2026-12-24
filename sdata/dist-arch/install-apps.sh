# shellcheck shell=bash
# Sourced by sdata/install/apps.sh. Arch Linux and derivatives.
#
# One metapackage; arch_install_pkgbuild already handles both repo and AUR.

have pacman || die "no pacman; sdata/dist-arch is for Arch and its derivatives"

# arch_install_paru and arch_install_pkgbuild, shared with install-deps.sh.
# Sourcing install-deps.sh to borrow them is not an option: it does its work at
# the top level, so it would re-run a full system upgrade on the way past.
# shellcheck source=sdata/lib/arch.sh
source "$REPO_ROOT/sdata/lib/arch.sh"

# local dependencies first; paru only knows the repos and the AUR
ARCH_APP_PKGBUILDS=(
    koompi-kiri
    koompi-apps
)

step "Arch: koompi-apps"
mapfile -t _koompi_pending < <(arch_pending_pkgbuilds "${ARCH_APP_PKGBUILDS[@]}")
if (( ${#_koompi_pending[@]} == 0 )); then
    ok "koompi-apps already installed and complete"
else
    # --only-apps skips the dependency step, and every browser here is an AUR build.
    arch_install_paru
    for _koompi_pkg in "${_koompi_pending[@]}"; do
        arch_install_pkgbuild "$_koompi_pkg" || return 1
    done
    unset _koompi_pkg
fi
unset _koompi_pending

# Infinitary follows its maker's releases, not this repo (infinitary.sh). A
# refused or failed build is reported, and the rest of the update goes on.
# shellcheck source=sdata/dist-arch/infinitary.sh
source "$REPO_ROOT/sdata/dist-arch/infinitary.sh"
install_infinitary || err "Infinitary was not installed; the rest of the update goes on"

# mpvpaper is the only piece of shipped configuration with no packaged home on
# any distro: switchwall.sh uses it to run a video file as the wallpaper. Every
# other wallpaper type works without it, so it is asked for rather than assumed.
if ! pacman -Qq mpvpaper >/dev/null 2>&1; then
    if confirm "Install mpvpaper? (lets you set a video as the wallpaper; AUR build)"; then
        arch_paru -S --needed --noconfirm mpvpaper
    fi
fi

# Lunar is an extra: new, dark only, and its author has not given it a licence, so it is
# built from their source on the machine that asks for it (koompi-lunar/PKGBUILD). A
# machine that has it keeps up with the pinned commit.
if pacman -Q koompi-lunar >/dev/null 2>&1; then
    arch_install_pkgbuild koompi-lunar || err "Lunar was not updated; the rest goes on"
elif offer "Install Lunar? (a glass file manager; it takes Super+E and opens folders, Dolphin stays)"; then
    if arch_install_pkgbuild koompi-lunar; then
        run xdg-mime default lunar.desktop inode/directory
    else
        err "Lunar was not installed; the rest goes on"
    fi
fi
