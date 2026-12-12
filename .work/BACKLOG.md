# Backlog: the December wave's item 9, the smaller items

Opened 2026-12-12 on the founder's "go". Rules for workers: `jobs/CONTRACT.md`.

## Baseline

- **Full suite on dev `bd3fe1501`** (H1 merged, 2026-12-12): 300 passed, 2 skipped (hypridle live lock, kiri dictation), 1 failed: `launcher_card` (known flake). Since then: roadmap and backlog commits, and `1f0ffa79e` (CI: an init, a machine id, an nm-applet stub in `test_session_autostart`).
- **CI on GitHub** (Tests workflow on again, 2026-12-12): run 48942957263 on dev failed 5 tests, all from the container (zombies under a non-reaping PID 1, no `/etc/machine-id`, no nm-applet); run 48944068682 on `1f0ffa79e`: 172 passed, 131 skipped, 0 failed.
- **Known flakes:** `test_launcher_card`; `test_overview_tiling`; `test_search_quicklook`; `test_lazy_surfaces`; `test_one_notice`'s Reduce Motion fade; `test_keyboard_bar_search_overview`'s tray Escape; a probe shell that vanishes with nothing in its log.

## Jobs

| Job | What | Owns (main paths) | State |
|---|---|---|---|
| J1 | Capture: gpu-screen-recorder first, QR decode | record.sh, ScreenRecording.qml, Captures.qml, regionSelector/, koompi-screencapture | merged `4d1df298e` |
| J2 | Per-app volume in the Sound list | Audio.qml, CcSoundPage.qml, SoundConfig.qml | dispatched |
| J3 | WezTerm on the fixed palette, dark and light | wezterm.lua | merged `a21855a49` |
| J4 | A wallpaper pack | wallpapers/, koompi-branding, Wallpapers.qml | merged |
| J5 | LocalSend | koompi-apps, Entries.qml | merged |

## Log

- 2026-12-12 lead: decided with Fable: five jobs as above. WezTerm stays dark by default (the founder is prefer-light and wants green on black; text keeps `#00ff66`), a light scheme by one line. Wallpapers: eight more from our own generator, committed as JPG. QR: a region-selector mode, `wl-copy --sensitive`, proven out of cliphist. Recording: gpu-screen-recorder when present, wf-recorder otherwise, bash glue (no new program, so no Rust). LocalSend: `localsend-bin` from the AUR like chrome and brave, found by search only.
- 2026-12-12 lead: J3 reported (`f2be8b4fb`). Dark: `#00ff66` on `#0e0e0f`, palette greens for cursor, selection, tabs; ANSI 0 lifted to 5.19:1, ANSI 15 pale green. Light by one line (`local scheme`), opaque. Applied its lead patch (Konsole KoompiGreen follows; `test_terminal_scheme` reads wezterm.lua through lua). Re-ran test_wezterm_palette, test_terminal_scheme, test_text_size, test_file_length: rc=0. The founder's own wezterm.lua is kept (still `#00ff66` on `#020403`). Open, outside J3: `palette.json`/`Appearance.qml` `term15` is still `#ffffff` (feeds foot etc.). Merged.
- 2026-12-12 lead: J5 reported (`fdfa566aa`, `2f894a871`). `localsend-bin` in koompi-apps, `localsend` in setup's APP_CMDS (the AUR PKGBUILD, read on GitHub's AUR mirror, links `/usr/bin/localsend` and installs `localsend.desktop`, so the guess holds). One search row "Share files with a phone" (share/phone/airdrop), present only when installed. Lead edit: test_search_commands 24 -> 25 leaves (J1's QR row makes it 26 at its merge). Re-ran test_search_commands, test_localsend (heavy), distro_recipes, manual_references, file_length, private_bus: rc=0. New string: "Share files with a phone". Port 53317 is open on the live machine (plain ufw rules). Founder installs with `paru -S --needed localsend-bin`. Merged.
- 2026-12-12 lead: J4 reported (`e46c28b95`, `4865bd314`, `40093b018`). Eight 3840x2160 JPGs from `abstract_wallpaper.py` with seeds in STYLE_GUIDE (3.1 MiB added); the tarball plan deleted; koompi-branding pkgrel 7. Found: nothing in setup ever placed wallpapers; new `install_wallpapers` in files.sh copies each once into Pictures/Wallpapers (state file `wallpapers-placed`, never over a user's file, never back after a delete). The picker opens on /usr/share/backgrounds/koompi when Pictures/Wallpapers is missing or empty. Accepted: koompi-synthwave stays 1920x1200 (brand art, no seed; not upscaled). Read the contact sheet: all ten calm and readable. Re-ran test_wallpaper_pack, test_wallpaper_pack_picker (heavy), update_from_git, update_go_back, hypr_overrides_survive_update, file_length: rc=0. Merged.
- 2026-12-12 lead: J1 reported (`40188716b`, `2ed5abec9`). record.sh picks gpu-screen-recorder when on PATH (`-w <monitor>` / `-w region -region WxH+X+Y`, `-f 60`, `-a default_output`), wf-recorder otherwise; stop is `pidof` both + SIGINT. Checked the flags against the Arch man page (region format WxH+X+Y, "compatible with slurp", so logical coordinates as wf-recorder got) and upstream (SIGINT saves; monitor capture goes through gsr-kms-server, which the package installs with admin capabilities, so no prompt is expected: live check). Read QR code: a region-selector mode, `read-qr.sh` (magick crop, zbarimg, `wl-copy --sensitive`, notice; a link opens only on click); proven out of cliphist in a nested session; zbar missing shows an install notice. Lead edits: file-length allowance 551 -> 534; search leaves 26 after J5 and J1. Re-ran test_search_commands, test_qr_decode, test_keyboard_bar_search_overview (heavy), capture_recorder, record_save_path, file_length, bar_widgets_scheme, private_bus: rc=0. New strings: Read QR code, QR code copied, No QR code found, Can't read QR codes, Install zbar first: sudo pacman -S zbar. Founder: `sudo pacman -S gpu-screen-recorder zbar`.
