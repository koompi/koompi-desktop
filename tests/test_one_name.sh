#!/usr/bin/env bash
# Roadmap decisions 1 and 2: people read one name, KOOMPI Desktop, and the desktop is a full fork of
# end-4's illogical-impulse that keeps the credit. The three old names stay out of every tracked file
# but the design record and the decision itself; About names KOOMPI Desktop and keeps end-4's link and
# Support button; UPSTREAM.md keeps the licence and the credit and no longer calls the shell "not
# original work"; the next ISO is built under the name.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ABOUT="$ROOT/dots/.config/quickshell/koompi/modules/settings/About.qml"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

git -C "$ROOT" rev-parse --git-dir > /dev/null 2>&1 || { echo "skip: not a git checkout"; exit 0; }

old="$(git -C "$ROOT" grep --no-color -nIE 'KOOMPI (DE|HD|Hyprland)\b' \
    -- ':!docs/design' ':!.work' ':!docs/roadmap.md' ':!tests/test_one_name.sh')"
[[ -z "$old" ]] || fail "an old name is back where people read it:
$old"

grep -qF 'Translation.tr("KOOMPI Desktop")' "$ABOUT" || fail "About does not name KOOMPI Desktop"
grep -qF 'url: "https://github.com/end-4/dots-hyprland"' "$ABOUT" || fail "About lost its link to end-4's illogical-impulse"
grep -qF 'Translation.tr("Support end-4")' "$ABOUT" || fail "About lost its Support end-4 button"

grep -qF 'GPL-3.0' "$ROOT/UPSTREAM.md" || fail "UPSTREAM.md no longer names the licence"
grep -qF 'https://github.com/sponsors/end-4' "$ROOT/UPSTREAM.md" || fail "UPSTREAM.md lost the credit to end-4"
grep -qiE 'not original work|divergence is small' "$ROOT/UPSTREAM.md" \
    && fail "UPSTREAM.md still calls KOOMPI Desktop not original work, or its divergence small"
grep -qF 'illogical-impulse' "$ROOT/README.md" || fail "the README lost the credit to end-4's illogical-impulse"

grep -q '^iso_name="koompi-desktop"' "$ROOT/sdata/dist-arch/iso/koompi/profiledef.sh" \
    || fail "the ISO is not built as koompi-desktop-*.iso"

(( failed == 0 )) || exit 1
echo "ok   one name: no KOOMPI DE, HD or Hyprland where people read; About, UPSTREAM.md and the README keep end-4's credit; the ISO is koompi-desktop"
