#!/usr/bin/env bash
# Guards: a failed cargo build stops the install with that error and nothing after it.
# Inside `( cd "$src" && run cargo build )` the die ended only the subshell, so setup
# went on to install a binary that was never built and failed a second time on that.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stub="$tmp/bin"
mkdir -p "$stub"

cat > "$stub/cargo" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == --version ]] && { echo 'cargo 1.97.1 (c980f4866 2026-06-30)'; exit 0; }
echo 'cargo: simulated build failure' >&2
exit 101
STUB
chmod +x "$stub/cargo"

run_setup() {
    PATH="$stub:$PATH" HOME="$tmp/home" NO_COLOR=1 KOOMPI_RUN_RETRIES=0 \
    XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" XDG_BIN_HOME="$tmp/home/.local/bin" \
    bash -c '
        set -uo pipefail
        REPO_ROOT="$1"; readonly REPO_ROOT
        ASSUME_YES=true
        source "$REPO_ROOT/sdata/lib/common.sh"
        source "$REPO_ROOT/sdata/install/setups.sh"
        "$2"
        echo "REACHED-AFTER-$2"
    ' _ "$REPO_ROOT" "$1" > "$tmp/out" 2>&1
}

for fn in setup_shell_services setup_globalmenu_rs; do
    run_setup "$fn" && fail "$fn exited 0 after cargo build failed"
    grep -q 'REACHED-AFTER' "$tmp/out" && fail "$fn: the install went on after the build failed: $(cat "$tmp/out")"
    grep -q 'command failed: cargo build' "$tmp/out" || fail "$fn: the cargo failure never surfaced: $(cat "$tmp/out")"
    grep -q 'command failed: install' "$tmp/out" && fail "$fn: tried to install the binary the failed build never made: $(cat "$tmp/out")"
done

printf 'cargo build abort test passed\n'
