#!/usr/bin/env bash
# The wallpaper pack: ten JPGs in wallpapers/, each a row in STYLE_GUIDE.md, every generated one at 3840x2160 or more
# with the seed that redraws it; the release-tarball plan gone; the package installing the set; and ./setup copying
# each into the picker's folder once, never over a file of the user's and never back after the user deleted it.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

command -v python3 > /dev/null 2>&1 || { echo "skip: python3 not installed"; exit 0; }

out="$(python3 -I - "$ROOT" <<'PY' 2>&1
import os, re, struct, subprocess, sys

root = sys.argv[1]
walls = os.path.join(root, "wallpapers")
gen = os.path.join(root, "dots/.config/quickshell/koompi/scripts/images/abstract_wallpaper.py")
bad = []

def jpeg_size(path):
    with open(path, "rb") as f:
        data = f.read()
    if data[:2] != b"\xff\xd8":
        return None
    i = 2
    while i + 4 <= len(data):
        if data[i] != 0xFF:
            i += 1
            continue
        marker = data[i + 1]
        if marker in (0xD8, 0x01) or 0xD0 <= marker <= 0xD7 or marker == 0xFF:
            i += 1 if marker == 0xFF else 2
            continue
        length = struct.unpack(">H", data[i + 2:i + 4])[0]
        if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            h, w = struct.unpack(">HH", data[i + 5:i + 9])
            return w, h
        i += 2 + length
    return None

listing = subprocess.run([sys.executable, "-I", gen, "--list"], capture_output=True, text=True).stdout
styles = set(re.search(r"^styles: (.*)$", listing, re.M).group(1).split())
palettes = set(re.search(r"^palettes: (.*)$", listing, re.M).group(1).split())

rows = {}
for line in open(os.path.join(walls, "STYLE_GUIDE.md"), encoding="utf-8"):
    m = re.match(r"\|\s*`(koompi-[a-z-]+\.jpg)`\s*\|([^|]*)\|([^|]*)\|([^|]*)\|", line)
    if m:
        rows[m.group(1)] = [c.strip() for c in m.group(2, 3, 4)]

files = sorted(f for f in os.listdir(walls) if f.lower().endswith((".jpg", ".jpeg")))
if len(files) != 10:
    bad.append(f"{len(files)} JPGs in wallpapers/, not ten: {files}")
for f in files:
    if f not in rows:
        bad.append(f"{f} has no row in STYLE_GUIDE.md")
for f in rows:
    if f not in files:
        bad.append(f"STYLE_GUIDE.md lists {f}, which is not in wallpapers/")

generated = 0
for f in files:
    size = jpeg_size(os.path.join(walls, f))
    if size is None:
        bad.append(f"{f} is not a JPEG with a frame header")
        continue
    style, palette, seed = rows.get(f, ["", "", ""])
    if style == "brand art":
        if size[0] < 1920 or size[1] < 1080:
            bad.append(f"{f} is {size[0]}x{size[1]}, under 1920x1080")
        continue
    generated += 1
    if size[0] < 3840 or size[1] < 2160:
        bad.append(f"{f} is {size[0]}x{size[1]}, under 3840x2160")
    if style not in styles or palette not in palettes or not seed.isdigit():
        bad.append(f"{f}: the guide's style {style!r}, palette {palette!r}, seed {seed!r} cannot redraw it")
    elif f != f"koompi-{style}-{palette}.jpg":
        bad.append(f"{f} is not named koompi-{style}-{palette}.jpg after its row")
    if os.path.getsize(os.path.join(walls, f)) >= 600_000:
        bad.append(f"{f} is {os.path.getsize(os.path.join(walls, f))} bytes, not under 600 KB")
if generated != 8:
    bad.append(f"{generated} generated wallpapers, not eight")

print("\n".join(bad) if bad else f"ten JPGs, {generated} generated at 3840x2160 with seeds")
sys.exit(1 if bad else 0)
PY
)" || fail "$out"
echo "ok   pack: $out"

[[ ! -e "$ROOT/wallpapers/build-tarball.sh" ]] || fail "wallpapers/build-tarball.sh, the unpublished tarball plan, is back"
pkgbuild="$ROOT/sdata/dist-arch/koompi-branding/PKGBUILD"
grep -qE 'build-tarball|wallpapers-v|tar\.zst' "$pkgbuild" && fail "the koompi-branding PKGBUILD still describes the tarball plan"
# shellcheck disable=SC2016
grep -qF 'install -m644 "$_repo_root/wallpapers/"*.jpg "$pkgdir/usr/share/backgrounds/koompi/"' "$pkgbuild" \
    || fail "the koompi-branding PKGBUILD no longer installs wallpapers/*.jpg to /usr/share/backgrounds/koompi"
echo "ok   package: the tarball plan is gone and koompi-branding installs the whole set"

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

place() { # place <home>: the setup step alone, as ./setup install and update run it
    (
        export HOME="$1" DRY_RUN=false ASSUME_YES=true NO_COLOR=1 REPO_ROOT="$ROOT"
        unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_BIN_HOME XDG_CACHE_HOME KOOMPI_STATE_DIR
        source "$ROOT/sdata/lib/common.sh"
        source "$ROOT/sdata/install/files.sh"
        install_wallpapers "$ROOT"
    ) > "$T/place.out" 2>&1 || fail "install_wallpapers failed: $(tail -5 "$T/place.out")"
}
count() { find "$1" -maxdepth 1 -name 'koompi-*.jpg' | wc -l; }

A="$T/fresh"
mkdir -p "$A"
place "$A"
(( $(count "$A/Pictures/Wallpapers") == 10 )) || fail "a fresh home got $(count "$A/Pictures/Wallpapers") wallpapers, not ten"
for f in "$ROOT"/wallpapers/*.jpg; do
    cmp -s -- "$f" "$A/Pictures/Wallpapers/${f##*/}" || fail "${f##*/} in the fresh home is not the shipped file"
    grep -qxF -- "$A/Pictures/Wallpapers/${f##*/}" "$A/.local/state/koompi/installed-files" \
        || fail "${f##*/} is not in the manifest, so uninstall would leave it"
done
echo "ok   setup: a fresh home gets all ten in Pictures/Wallpapers, each in the manifest"

B="$T/founder"
mkdir -p "$B/Pictures/Wallpapers/Abstract"
cp -- "$ROOT/wallpapers/koompi-antlers.jpg" "$ROOT/wallpapers/koompi-synthwave.jpg" "$B/Pictures/Wallpapers/"
printf 'his own\n' > "$B/Pictures/Wallpapers/koompi-orbs-dawn.jpg"
printf 'mine\n' > "$B/Pictures/Wallpapers/random_wallpaper.png"
printf 'abstract\n' > "$B/Pictures/Wallpapers/Abstract/abstract-folds-dusk-1.png"
place "$B"
(( $(count "$B/Pictures/Wallpapers") == 10 )) || fail "a home with the two shipped before has $(count "$B/Pictures/Wallpapers"), not ten"
[[ "$(cat "$B/Pictures/Wallpapers/koompi-orbs-dawn.jpg")" == 'his own' ]] || fail "setup replaced a file of the user's by the same name"
[[ "$(cat "$B/Pictures/Wallpapers/random_wallpaper.png")" == mine && -f "$B/Pictures/Wallpapers/Abstract/abstract-folds-dusk-1.png" ]] \
    || fail "setup touched the user's own wallpapers"
grep -qxF -- "$B/Pictures/Wallpapers/koompi-orbs-dawn.jpg" "$B/.local/state/koompi/installed-files" \
    && fail "the user's own file went into the manifest, so uninstall would delete it"
grep -qxF -- "$B/Pictures/Wallpapers/koompi-antlers.jpg" "$B/.local/state/koompi/installed-files" \
    && fail "a wallpaper the user already had went into the manifest, so uninstall would delete it"
grep -q '7 new wallpaper(s)' "$T/place.out" || fail "setup did not say how many it added: $(cat "$T/place.out")"
echo "ok   setup: a home that had the two gets the rest, and its own files are untouched and kept out of the manifest"

snapshot() { (cd -- "$1" && find . -type f -exec md5sum {} + | sort -k2); }
before="$(snapshot "$B/Pictures")"
place "$B"
[[ "$(snapshot "$B/Pictures")" == "$before" ]] || fail "a second update changed Pictures"
rm -- "$B/Pictures/Wallpapers/koompi-dunes-dusk.jpg"
place "$B"
[[ ! -e "$B/Pictures/Wallpapers/koompi-dunes-dusk.jpg" ]] || fail "a wallpaper the user deleted came back on the next update"
echo "ok   setup: a second update changes nothing, and a deleted wallpaper stays deleted"

if command -v xdg-user-dir > /dev/null 2>&1; then
    C="$T/bilder"
    mkdir -p "$C/.config"
    # shellcheck disable=SC2016
    printf 'XDG_PICTURES_DIR="$HOME/Bilder"\n' > "$C/.config/user-dirs.dirs"
    place "$C"
    (( $(count "$C/Bilder/Wallpapers") == 10 )) || fail "with Pictures renamed to Bilder the wallpapers did not land in Bilder/Wallpapers"
    [[ ! -e "$C/Pictures" ]] || fail "setup made ~/Pictures although user-dirs names Bilder"
    echo "ok   setup: a renamed Pictures folder (user-dirs.dirs) is the one that gets them"
fi

echo "wallpaper pack test passed"
