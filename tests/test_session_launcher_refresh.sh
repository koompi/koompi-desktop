#!/usr/bin/env bash
# setups/session.sh refreshes a /usr/bin/koompi-session no package owns. An older installer
# (or a hand install) put one there on some machines, and setup took any /usr/bin copy for the
# package's and left it alone, so the launcher on those machines never changed again: this one
# ran a July copy on 2026-11-03, without the crash handling a repository update had shipped.
# A package's copy and a file that is not KOOMPI's are still left alone.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SETUPS="$REPO_ROOT/sdata/install/setups/session.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# shellcheck source=/dev/null
source "$SETUPS" || fail "session.sh cannot be sourced on its own"
declare -F koompi_session_launcher_unpackaged > /dev/null \
    || fail "session.sh does not define koompi_session_launcher_unpackaged"

mkdir -p "$tmp/bin"
cat > "$tmp/bin/pacman" << SH
#!/usr/bin/env bash
[[ \$1 == -Qqo ]] || exit 2
[[ \$2 == "$tmp/owned" ]] && { echo koompi-session; exit 0; }
echo "error: No package owns \$2" >&2
exit 1
SH
chmod +x "$tmp/bin/pacman"
printf '#!/usr/bin/env bash\n# koompi-session - launch the KOOMPI desktop session.\n' > "$tmp/stale"
cp "$tmp/stale" "$tmp/owned"
printf '#!/bin/sh\nexec sway\n' > "$tmp/foreign"

PATH="$tmp/bin:$PATH" koompi_session_launcher_unpackaged "$tmp/stale" \
    || fail "a KOOMPI launcher no package owns is not refreshed"
PATH="$tmp/bin:$PATH" koompi_session_launcher_unpackaged "$tmp/owned" \
    && fail "the koompi-session package's own launcher would be overwritten"
PATH="$tmp/bin:$PATH" koompi_session_launcher_unpackaged "$tmp/foreign" \
    && fail "a launcher that is not KOOMPI's would be overwritten"
# no pacman: nothing can tell a package's copy apart, so it is left alone
mkdir -p "$tmp/nopacman" && ln -s "$(command -v grep)" "$tmp/nopacman/grep"
PATH="$tmp/nopacman" koompi_session_launcher_unpackaged "$tmp/stale" \
    && fail "without pacman a /usr/bin launcher would be overwritten"

# shellcheck disable=SC2016  # literal source text
grep -q 'koompi_session_launcher_unpackaged /usr/bin/koompi-session' "$SETUPS" \
    || fail "setup_system_session does not use koompi_session_launcher_unpackaged for /usr/bin"
echo "ok"
