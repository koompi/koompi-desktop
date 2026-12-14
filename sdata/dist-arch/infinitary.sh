# shellcheck shell=bash
# Sourced by install-apps.sh, which installs it, and update.sh, which keeps an
# installed one current. Infinitary (github.com/infinitary-labs/infinitary-apps),
# the AI studio with a crew of agents, from its maker's own Arch recipe.
#
# No copy of the recipe lives in this repo: every update reads the maker's latest
# stable release, so a new Infinitary reaches a machine that has it on its next
# `./setup update` with no commit here (the update does not offer it to one that
# does not: it never re-offers the app set). The app's own update notice stays on as
# well; for an Arch install it shows the same download-check-makepkg command.
# The recipe is checked before it is built: its published checksum, its name and
# version, and that it downloads only from the maker's host with pinned sums.

INFINITARY_REPO='infinitary-labs/infinitary-apps'
INFINITARY_HOST='https://downloads.getinfinitary.com/'

# The latest stable release's version, without the v; nothing when it cannot be read.
infinitary_latest_version() {
    local tag
    tag="$(curl -fsSL --max-time 20 "https://api.github.com/repos/$INFINITARY_REPO/releases/latest" 2>/dev/null |
        jq -r '.tag_name // empty' 2>/dev/null)"
    [[ "$tag" =~ ^v[0-9]+(\.[0-9]+)+$ ]] && printf '%s\n' "${tag#v}"
}

# A downloaded recipe is built only if it is the one released for $2 and fetches
# nothing but the maker's own files, each with a pinned checksum.
infinitary_recipe_ok() {
    local dir="$1" version="$2" name ver sums src
    name="$(cd -- "$dir" && bash -c 'source ./PKGBUILD >/dev/null 2>&1; printf %s "$pkgname"')"
    ver="$(cd -- "$dir" && bash -c 'source ./PKGBUILD >/dev/null 2>&1; printf %s "$pkgver"')"
    [[ "$name" == infinitary-bin && "$ver" == "$version" ]] || { err "Infinitary: the recipe is for '$name $ver', not infinitary-bin $version"; return 1; }
    src="$(cd -- "$dir" && bash -c 'source ./PKGBUILD >/dev/null 2>&1; printf "%s\n" "${source[@]}"')"
    sums="$(cd -- "$dir" && bash -c 'source ./PKGBUILD >/dev/null 2>&1; printf "%s\n" "${sha256sums[@]}"')"
    [[ -n "$src" ]] || { err "Infinitary: the recipe downloads nothing"; return 1; }
    local line
    while IFS= read -r line; do
        [[ "${line#*::}" == "$INFINITARY_HOST"* ]] || { err "Infinitary: the recipe downloads from somewhere else: $line"; return 1; }
    done <<< "$src"
    while IFS= read -r line; do
        [[ "$line" =~ ^[0-9a-f]{64}$ ]] || { err "Infinitary: the recipe has an unpinned checksum"; return 1; }
    done <<< "$sums"
}

install_infinitary() {
    step "Infinitary"
    local latest installed
    installed="$(pacman -Q infinitary-bin 2>/dev/null | cut -d' ' -f2)"
    latest="$(infinitary_latest_version)"
    if [[ -z "$latest" ]]; then
        # offline or rate-limited: an update must not fail for it
        warn "Infinitary: could not read its latest release; ${installed:+keeping $installed, }trying again next update"
        return 0
    fi
    local cmp=''
    [[ -n "$installed" ]] && cmp="$(vercmp "${installed%-*}" "$latest" 2>/dev/null)"
    # a vercmp that failed is not "up to date" (as arch_pkgbuild_satisfied)
    if [[ "$cmp" =~ ^-?[0-9]+$ ]] && (( cmp >= 0 )); then
        ok "Infinitary $installed is the latest"
        return 0
    fi

    local dir base="https://github.com/$INFINITARY_REPO/releases/download/v$latest/infinitary-bin-$latest.PKGBUILD"
    dir="$(mktemp -d)"
    if ! curl -fsSL --max-time 60 -o "$dir/PKGBUILD" "$base" ||
        ! curl -fsSL --max-time 60 -o "$dir/PKGBUILD.sha256" "$base.sha256"; then
        warn "Infinitary: could not download the $latest recipe; trying again next update"
        rm -rf -- "$dir"
        return 0
    fi
    # the .sha256 names the release's file name; check the bytes against its sum
    if ! printf '%s  %s\n' "$(cut -d' ' -f1 "$dir/PKGBUILD.sha256")" "$dir/PKGBUILD" | sha256sum -c --quiet - >/dev/null 2>&1; then
        err "Infinitary: the $latest recipe does not match its published checksum; not installed"
        rm -rf -- "$dir"
        return 1
    fi
    infinitary_recipe_ok "$dir" "$latest" || { rm -rf -- "$dir"; return 1; }

    info "Infinitary ${installed:+$installed -> }$latest (a 260 MB download)"
    if [[ "${DRY_RUN:-false}" == true ]]; then
        rm -rf -- "$dir"
        return 0
    fi
    sudo_refresh
    if ! (cd -- "$dir" && makepkg -si --needed --noconfirm); then
        err "Infinitary $latest did not build"
        rm -rf -- "$dir"
        return 1
    fi
    rm -rf -- "$dir"
    ok "Infinitary $latest installed"
}
