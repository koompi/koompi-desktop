#!/usr/bin/env bash
# makepkg saves its downloads next to the PKGBUILD, and an untracked file in the
# checkout stopped `./setup update` pulling: ttf-koompi-space-grotesk's font and
# OFL.txt held every machine that built it. Pins: setup's makepkg downloads into a
# cache per package (two fonts both fetch an OFL.txt that differ), and every
# download a setup-built PKGBUILD names is ignored in the tree as a second guard.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/sdata/dist-arch"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

list() {
    sed -n "/^$1=(/,/^)/p" "$2" | sed -e '/^[A-Z_]*=(/d' -e '/^)/d' -e 's/#.*//' | tr -d ' \t' | grep -v '^$'
}
mapfile -t metas < <(list ARCH_DEP_PKGBUILDS "$DIST/install-deps.sh"; list ARCH_APP_PKGBUILDS "$DIST/install-apps.sh")
(( ${#metas[@]} > 2 )) || fail "could not read the PKGBUILD lists"

# --- setup's build: makepkg's SRCDEST is outside the checkout, one per package ---
mkdir -p "$T/pkgs"
(
    export HOME="$T/home" XDG_CACHE_HOME="$T/cache" NO_COLOR=1
    # shellcheck disable=SC2034  # read by the sourced helpers
    DRY_RUN=false ASSUME_YES=true KOOMPI_RUN_RETRIES=0 REPO_ROOT="$ROOT"
    # shellcheck source=../sdata/lib/common.sh
    source "$ROOT/sdata/lib/common.sh"
    # shellcheck source=../sdata/lib/arch.sh
    source "$ROOT/sdata/lib/arch.sh"
    pacman() { case "$1" in -Q) return 1 ;; -T) return 0 ;; *) printf 'pacman %s\n' "$*" >> "$T/calls" ;; esac; }
    sudo() { "$@"; }
    sudo_refresh() { :; }
    paru() { printf 'paru %s\n' "$*" >> "$T/calls"; return 1; }
    makepkg() {
        if [[ "$1" == --packagelist ]]; then
            : > "$T/pkgs/${PWD##*/}.pkg.tar.zst"
            printf '%s\n' "$T/pkgs/${PWD##*/}.pkg.tar.zst"
            return 0
        fi
        printf '%s\t%s\n' "${PWD##*/}" "${SRCDEST:-}" >> "$T/builds"
    }
    for meta in "${metas[@]}"; do
        arch_install_pkgbuild "$meta" > "$T/out.$meta" 2>&1 || { cat "$T/out.$meta" >&2; exit 1; }
    done
) || fail "arch_install_pkgbuild failed with every tool stubbed"

[[ -s "$T/builds" ]] || fail "no build reached makepkg"
declare -A seen=()
while IFS=$'\t' read -r meta srcdest; do
    [[ -n "$srcdest" ]] || fail "$meta: makepkg saves its downloads in the checkout (no SRCDEST)"
    [[ "$srcdest" == /* ]] || fail "$meta: SRCDEST $srcdest is not absolute"
    case "$srcdest/" in "$ROOT"/*) fail "$meta: SRCDEST $srcdest is inside the checkout" ;; esac
    [[ -d "$srcdest" ]] || fail "$meta: SRCDEST $srcdest was not created, and makepkg refuses a missing one"
    [[ -z "${seen[$srcdest]:-}" ]] || fail "$meta and ${seen[$srcdest]} share SRCDEST $srcdest; same-named sources would collide"
    seen[$srcdest]="$meta"
done < "$T/builds"
echo "ok   setup's makepkg downloads into a cache of its own per package, outside the checkout"

# --- the second guard: every download is ignored where makepkg would put it ---
if ! git -C "$ROOT" rev-parse --is-inside-work-tree > /dev/null 2>&1; then
    echo "skip: not a git checkout, so nothing to ignore"
    echo "arch sources outside tree test passed"
    exit 0
fi
for meta in "${metas[@]}"; do
    while IFS= read -r src; do
        [[ "$src" == *://* ]] || continue
        if [[ "$src" == *::* ]]; then
            name="${src%%::*}"
        else
            name="${src%%#*}"; name="${name%%\?*}"; name="${name##*/}"; name="${name%.git}"
        fi
        path="sdata/dist-arch/$meta/$name"
        [[ "$src" == git+* || "$src" == *::git+* ]] && path="$path/HEAD"
        git -C "$ROOT" check-ignore -q --no-index -- "$path" \
            || fail "$meta downloads $name into the checkout and nothing ignores it, so it would stop ./setup update pulling"
    done < <(source=(); source_x86_64=(); source "$DIST/$meta/PKGBUILD" 2>/dev/null; printf '%s\n' "${source[@]}" "${source_x86_64[@]}")
done
echo "ok   every download a setup-built PKGBUILD names is ignored in the tree"

echo "arch sources outside tree test passed"
