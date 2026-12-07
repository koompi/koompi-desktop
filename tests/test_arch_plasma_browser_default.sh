#!/usr/bin/env bash
# Guards: plasma-browser-integration pulls about 600 MiB of Plasma onto a desktop that
# has no KDE, so it goes in only when someone types yes. Under -y, as every ISO install
# runs, and at a bare Enter, it stays out.
#
# Sources the real install-deps.sh with pacman shadowed; touches no package.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# recipe ASSUME_YES REPLY: the pacman calls the recipe made, one per line
recipe() {
    : > "$tmp/calls"
    (
        # shellcheck source=sdata/lib/common.sh
        source "$REPO_ROOT/sdata/lib/common.sh"
        ASSUME_YES="$1"
        # shellcheck disable=SC2329
        pacman() {
            printf '%s\n' "$*" >> "$tmp/calls"
            case "$1" in
                -Qq) [[ $# -eq 1 ]]; return ;;
                # the epoch puts every meta, koompi-icons' dated pkgver too, at current
                -Q) printf '%s 99:0-0\n' "$2" ;;
            esac
            return 0
        }
        # shellcheck disable=SC2329
        sudo() { "$@"; }
        # shellcheck disable=SC2329
        makepkg() { printf 'makepkg %s\n' "$*" >> "$tmp/calls"; return 1; }
        # shellcheck disable=SC2329
        paru() { [[ "$1" == --version ]] && return 0; printf 'paru %s\n' "$*" >> "$tmp/calls"; return 1; }
        # shellcheck source=sdata/dist-arch/install-deps.sh
        source "$REPO_ROOT/sdata/dist-arch/install-deps.sh"
    ) <<< "$2" > "$tmp/out" 2>&1 || fail "the recipe failed against the stubbed pacman: $(cat "$tmp/out")"
    grep -q -E '^(makepkg|paru) ' "$tmp/calls" && fail "the recipe went on to build: $(cat "$tmp/calls")"
    grep -q '^-S .*plasma-browser-integration' "$tmp/calls"
}

recipe true '' && fail "-y installed plasma-browser-integration"
recipe false '' && fail "a bare Enter installed plasma-browser-integration"
recipe false 'y' || fail "typing y did not install plasma-browser-integration: $(cat "$tmp/calls")"

printf 'plasma-browser-integration default-no test passed\n'
