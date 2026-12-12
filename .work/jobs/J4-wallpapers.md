# J4. A wallpaper pack

Rules: `jobs/CONTRACT.md`. Reason: `docs/design/omarchy-4.6-2026-12.md:79` ("Two wallpapers ship today"). No new program: the generator exists (Python, stdlib only).

## Facts the lead checked

- `wallpapers/` holds `koompi-antlers.jpg` and `koompi-synthwave.jpg`, `STYLE_GUIDE.md`, and `build-tarball.sh` (a release-tarball plan, never published).
- `sdata/dist-arch/koompi-branding/PKGBUILD:39-47` installs `wallpapers/*.jpg` to `/usr/share/backgrounds/koompi/`.
- `dots/.config/quickshell/koompi/scripts/images/abstract_wallpaper.py` draws SVG (styles in `abstract/`, palettes in `abstract/common.py`, `--seed`), rendered by `rsvg-convert`.
- `dots/.config/quickshell/koompi/services/Wallpapers.qml:22` defaults the picker to `~/Pictures/Wallpapers`. On the founder's machine that folder holds the two shipped JPGs, `Abstract/`, `Cambodia/` and random ones. How the git route (`./setup`) puts the shipped JPGs there is not yet known: find it.

## Decided

1. Eight new wallpapers, ten in all, from our own generator with fixed seeds, rendered once at 3840x2160 and committed as JPG in `wallpapers/` (aim under 600 KB each). Pick across styles and palettes for range; follow `STYLE_GUIDE.md` (calm, readable behind the bar). Record each one's style, palette and seed in `STYLE_GUIDE.md` so any can be redrawn.
2. Name them plainly (`koompi-<style>-<palette>.jpg`). Each is our own work: no sidecar licence needed beyond a line in the guide.
3. Delete the tarball plan: `build-tarball.sh` and the PKGBUILD comment about it.
4. Both routes show the pack: the package installs to `/usr/share/backgrounds/koompi/`; the git route puts them wherever it puts the two today. The founder must see all ten in the picker after `./setup update`, without losing his own files.
5. If `~/Pictures/Wallpapers` is missing or empty, the picker opens on `/usr/share/backgrounds/koompi`.
6. The default wallpaper does not change.

## Owns

`wallpapers/**`, `sdata/dist-arch/koompi-branding/PKGBUILD`, `dots/.config/quickshell/koompi/services/Wallpapers.qml`, the setup step that places wallpapers (once found, if no other job owns it: it does not), and new `tests/test_wallpaper_pack*.sh`.

## Done means

- A test: ten JPGs, each at least 3840x2160 (read the JPEG header; python stdlib), each listed with a seed in the guide, the tarball plan gone, and an empty Pictures folder making the picker open on the system folder.
- A contact sheet of all ten (one PNG, read it in full) in the handoff folder for the lead.
- Each image's size; the total added to git.
