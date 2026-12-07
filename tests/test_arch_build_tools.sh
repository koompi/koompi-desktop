#!/usr/bin/env bash
# Guards: setup builds koompi-shelld and the global menu with cargo and the CLI with zig,
# so the dependency metas have to install both. Rust came in only through koompi-kiri's
# makedepends, and kiri is an app: with --no-apps the Wi-Fi list, the charge limit and
# the bar's app menus came up empty.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$REPO_ROOT/sdata/dist-arch"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

mapfile -t metas < <(
    sed -n '/^ARCH_DEP_PKGBUILDS=(/,/^)/p' "$DIST/install-deps.sh" |
        sed -e '/^[A-Z_]*=(/d' -e '/^)/d' -e 's/#.*//' | tr -d ' \t' | grep -v '^$'
)
(( ${#metas[@]} )) || fail "could not read ARCH_DEP_PKGBUILDS"

declare -A dep=()
for meta in "${metas[@]}"; do
    [[ -f "$DIST/$meta/PKGBUILD" ]] || fail "$meta is listed but has no PKGBUILD"
    while IFS= read -r d; do
        [[ -n "$d" ]] && dep["${d%%[<>=]*}"]="$meta"
    done < <(depends=(); source "$DIST/$meta/PKGBUILD" 2>/dev/null; printf '%s\n' "${depends[@]}")
done

# tool the setups call -> the packages that provide it
declare -A provided_by=([cargo]="rust rustup" [zig]="zig")
for tool in "${!provided_by[@]}"; do
    grep -q -E "(^|[[:space:]])$tool build" "$REPO_ROOT"/sdata/install/setups/*.sh || continue
    found=''
    for pkg in ${provided_by[$tool]}; do
        [[ -n "${dep[$pkg]:-}" ]] && found="${dep[$pkg]}"
    done
    [[ -n "$found" ]] || fail "setup runs \`$tool build\` but no dependency meta installs ${provided_by[$tool]// / or }"
done

printf 'arch build tools test passed\n'
