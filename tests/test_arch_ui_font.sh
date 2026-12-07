#!/usr/bin/env bash
# Guards: every face Config.qml names comes with the dependency metas. Google Sans Flex,
# the shell's main face, came with nothing, so every fresh install drew the shell in a
# fallback face. A face built from sdata/dist-arch is pinned: a commit and real checksums.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$REPO_ROOT/sdata/dist-arch"
CONFIG="$REPO_ROOT/dots/.config/quickshell/koompi/modules/common/Config.qml"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

declare -A installs=(
    ["Google Sans Flex"]=ttf-koompi-google-sans-flex
    ["JetBrains Mono NF"]=ttf-jetbrains-mono-nerd
    ["Readex Pro"]=ttf-readex-pro
    ["Space Grotesk"]=ttf-koompi-space-grotesk
)

mapfile -t faces < <(
    sed -n '/property JsonObject fonts: JsonObject {/,/^ *}/p' "$CONFIG" |
        sed -n 's/^ *property string [a-zA-Z]*: "\([^"]*\)".*/\1/p' | sort -u
)
(( ${#faces[@]} )) || fail "could not read the fonts block of Config.qml"

mapfile -t metas < <(
    sed -n '/^ARCH_DEP_PKGBUILDS=(/,/^)/p' "$DIST/install-deps.sh" |
        sed -e '/^[A-Z_]*=(/d' -e '/^)/d' -e 's/#.*//' | tr -d ' \t' | grep -v '^$'
)
declare -A on_route=()
for meta in "${metas[@]}"; do
    on_route["$meta"]=1
    while IFS= read -r d; do
        [[ -n "$d" ]] && on_route["${d%%[<>=]*}"]=1
    done < <(depends=(); source "$DIST/$meta/PKGBUILD" 2>/dev/null; printf '%s\n' "${depends[@]}")
done

for face in "${faces[@]}"; do
    pkg="${installs[$face]:-}"
    [[ -n "$pkg" ]] || fail "Config.qml names \"$face\"; add the package that installs it to this test"
    [[ -n "${on_route[$pkg]:-}" ]] || fail "\"$face\" ($pkg) is installed by no dependency meta"
    [[ -f "$DIST/$pkg/PKGBUILD" ]] || continue
    (
        source "$DIST/$pkg/PKGBUILD"
        [[ -n "${_commit:-}" ]] || fail "$pkg is not pinned to a commit"
        for s in "${source[@]}"; do [[ "$s" == *"/$_commit/"* ]] || fail "$pkg source not at its pinned commit: $s"; done
        for c in "${sha256sums[@]}"; do [[ "$c" =~ ^[0-9a-f]{64}$ ]] || fail "$pkg has a checksum that checks nothing: $c"; done
        [[ "$(declare -p license)" == *OFL* ]] || fail "$pkg is not under the OFL"
    ) || exit 1
done

printf 'arch UI font test passed\n'
