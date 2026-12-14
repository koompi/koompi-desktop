#!/usr/bin/env bash
# shellcheck disable=SC2015 # pass only prints, so "&& pass || fail" reads as if-then-else here
# Guards sdata/dist-arch/infinitary.sh: Infinitary follows its maker's latest
# stable release on every update, and a recipe is built only when it matches its
# published checksum, is infinitary-bin at the released version, and downloads
# only from the maker's host with pinned sums. Offline is a warning, not a failed
# update. curl, pacman and makepkg are shadowed; nothing is downloaded or built.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
pass() { printf '  ok %s\n' "$1"; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"

# recipe <version> <source url> <sum>
recipe() {
    cat > "$tmp/PKGBUILD.fixture" <<EOF
pkgname=infinitary-bin
pkgver=$1
pkgrel=1
arch=('x86_64')
source=("infinitary-$1-linux-amd64.deb::$2")
sha256sums=('$3')
package() { :; }
EOF
}
GOOD_SUM="$(printf 'x' | sha256sum | cut -d' ' -f1)"
GOOD_SRC="https://downloads.getinfinitary.com/releases/v0.8.18/infinitary-0.8.18-linux-amd64.deb"

cat > "$tmp/bin/curl" <<SH
#!/usr/bin/env bash
out=''; url=''
while (( \$# )); do case "\$1" in -o) out="\$2"; shift 2 ;; --max-time) shift 2 ;; -*) shift ;; *) url="\$1"; shift ;; esac; done
[[ -n "\${FAKE_OFFLINE:-}" ]] && exit 6
case "\$url" in
    https://api.github.com/*/releases/latest) printf '{"tag_name":"v%s"}\n' "\$FAKE_LATEST" ;;
    *.PKGBUILD) cp "$tmp/PKGBUILD.fixture" "\$out" ;;
    *.PKGBUILD.sha256)
        if [[ -n "\${FAKE_BAD_SUM:-}" ]]; then printf '%064d  infinitary-bin.PKGBUILD\n' 0 > "\$out"
        else printf '%s  infinitary-bin-%s.PKGBUILD\n' "\$(sha256sum "$tmp/PKGBUILD.fixture" | cut -d' ' -f1)" "\$FAKE_LATEST" > "\$out"; fi ;;
    *) exit 22 ;;
esac
SH
cat > "$tmp/bin/pacman" <<SH
#!/usr/bin/env bash
[[ "\$1" == -Q && -n "\${FAKE_INSTALLED:-}" ]] && { printf 'infinitary-bin %s\n' "\$FAKE_INSTALLED"; exit 0; }
exit 1
SH
cat > "$tmp/bin/makepkg" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$tmp/built"
SH
chmod +x "$tmp/bin"/*

# run <label>; prints rc, leaves the log in $tmp/log and the builds in $tmp/built
run() {
    : > "$tmp/built"
    PATH="$tmp/bin:$PATH" REPO_ROOT="$REPO_ROOT" NO_COLOR=1 DRY_RUN="${DRY_RUN:-false}" bash -c '
        source "$REPO_ROOT/sdata/lib/common.sh"
        sudo_refresh() { :; }
        source "$REPO_ROOT/sdata/dist-arch/infinitary.sh"
        install_infinitary' > "$tmp/log" 2>&1
}
built() { [[ -s "$tmp/built" ]]; }

recipe 0.8.18 "$GOOD_SRC" "$GOOD_SUM"

FAKE_LATEST=0.8.18 run; rc=$?
{ (( rc == 0 )) && built && grep -q -- '-si --needed --noconfirm' "$tmp/built"; } &&
    pass "not installed: the latest release's recipe is built" || { cat "$tmp/log"; fail "not installed: no build (rc $rc)"; }

FAKE_LATEST=0.8.18 FAKE_INSTALLED=0.8.18-1 run; rc=$?
{ (( rc == 0 )) && ! built && grep -q 'is the latest' "$tmp/log"; } &&
    pass "the latest installed: nothing built" || { cat "$tmp/log"; fail "the latest installed: rc $rc or a build"; }

FAKE_LATEST=0.8.18 FAKE_INSTALLED=0.8.17-1 run; rc=$?
{ (( rc == 0 )) && built; } && pass "an older one installed: updated" || { cat "$tmp/log"; fail "an older one installed: not updated"; }

FAKE_LATEST=0.8.18 FAKE_BAD_SUM=1 run; rc=$?
{ (( rc != 0 )) && ! built; } && pass "a recipe off its published checksum: refused" || fail "a checksum mismatch was built (rc $rc)"

FAKE_LATEST=0.8.19 run; rc=$?
{ (( rc != 0 )) && ! built; } && pass "a recipe for another version than the release: refused" || fail "a version mismatch was built"

recipe 0.8.18 "https://example.invalid/infinitary.deb" "$GOOD_SUM"
FAKE_LATEST=0.8.18 run; rc=$?
{ (( rc != 0 )) && ! built; } && pass "a recipe downloading from another host: refused" || fail "another host was built"

recipe 0.8.18 "$GOOD_SRC" SKIP
FAKE_LATEST=0.8.18 run; rc=$?
{ (( rc != 0 )) && ! built; } && pass "a recipe with an unpinned checksum: refused" || fail "SKIP was built"

recipe 0.8.18 "$GOOD_SRC" "$GOOD_SUM"
FAKE_OFFLINE=1 FAKE_INSTALLED=0.8.18-1 run; rc=$?
{ (( rc == 0 )) && ! built && grep -q 'could not read its latest release' "$tmp/log"; } &&
    pass "offline: a warning, the update goes on" || { cat "$tmp/log"; fail "offline failed the step (rc $rc)"; }

FAKE_LATEST=0.8.18 FAKE_INSTALLED=0.8.17-1 DRY_RUN=true run; rc=$?
{ (( rc == 0 )) && ! built; } && pass "--dry-run: checked, nothing built" || fail "--dry-run built (rc $rc)"

# an update keeps an installed one current and offers it to nobody (update.sh
# never re-offers the app set), and --no-apps / --only-files leave it alone
grep -qF "if \$DO_APPS && pacman -Qq infinitary-bin" "$REPO_ROOT/sdata/install/update.sh" &&
    grep -q 'install_infinitary || err' "$REPO_ROOT/sdata/install/update.sh" &&
    pass "update.sh keeps an installed one current, under DO_APPS" || fail "update.sh does not update an installed Infinitary"

# the app step runs it, and a failure there does not stop the update
grep -q 'install_infinitary || err' "$REPO_ROOT/sdata/dist-arch/install-apps.sh" &&
    pass "install-apps.sh runs it without stopping on it" || fail "install-apps.sh does not run install_infinitary || err"

(( failed == 0 )) && echo "ok   Infinitary follows its maker's releases, built only from a checked recipe"
exit "$failed"
