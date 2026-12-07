#!/usr/bin/env bash
# A37: the shell writes to the journal only when something failed, and then as console.warn or console.error.
# console.log, console.info, console.debug and print() lines were chatter: one wrote a notification's command line
# on every action. Comment lines and the vendored fuzzysort.js do not count.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

chatter="$(grep -rnE --include='*.qml' --include='*.js' '(\bconsole\.(log|info|debug)|(^|[^.[:alnum:]_])print)\(' "$SHELL_ROOT" \
    | grep -v '/fuzzysort\.js:' | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*)')"
if [[ -n "$chatter" ]]; then
    echo "$chatter" >&2
    fail "$(wc -l <<< "$chatter") line(s) log what is not a failure: drop them, or make a failure console.warn"
fi
echo "ok   static: no console.log, console.info, console.debug or print() in the shell's live code"
