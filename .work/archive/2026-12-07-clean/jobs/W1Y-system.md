# W1Y: the system side, upstream leftovers out, five install bugs fixed

Contract: `.work/jobs/CONTRACT.md`. Evidence: `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/B.md` (B1-B56), `/home/userx/.tmp/AUDIT-handoff/B/fork-pkgs.md` (B200-B226), `/home/userx/.tmp/AUDIT-handoff/B/fork-hypr.md` (B300-B324), `E.md` (E48), `D.md` (D8), `C-I.md` (C-I2, the `koompi-oem` lines). Handoff dir: `/home/userx/.tmp/W1Y-handoff/`.

## Your IDs

Part 1, fixes, each with a test that fails without it:
- **B28** every fresh install draws the shell in a fallback face: the UI font, Google Sans Flex (`Config.qml:222-224`), is installed by nothing; this machine has a copy in `~/.local/share/fonts/illogical-impulse-google-sans-flex/` that no package owns. Package it like `sdata/dist-arch/ttf-koompi-space-grotesk/`, on the git install route. **Licence first:** it must be in google/fonts under `ofl/`. The one network use allowed in this job: fetch the font and its `OFL.txt` from `raw.githubusercontent.com/google/fonts` (and the GitHub API to pin a commit) to write the PKGBUILD's checksums. If it is not there under `ofl/`, stop B28 and report. Build the package with `makepkg` in your handoff dir if you like; never install it.
- **B218** nothing installs Rust: koompi-shelld and the global menu build only because Kiri's package pulls `rust`, so with `--no-apps` the Wi-Fi list and the charge limit come up empty.
- **B217** every ISO install pulls about 600 MiB of Plasma: `-y` answers yes to `plasma-browser-integration` (`install-deps.sh:109`). Default to no.
- **B32** machines without a touchscreen get a failed unit at every login: `touch-gestures` exits 1 under `Restart=on-failure`.
- **B29** the cargo builds run in the `( cd && run )` subshell that `common.sh` forbids, so a failed build shows a second, misleading error (`setups/system.sh:20`, `globalmenu.sh:19`).

Part 2, delete:
- **B1-B9, B12, B13, B15** `dots-extra/`, `dots/.config/zshrc.d/`, `fish/auto-Hypr.fish`, `Kvantum/`, the matugen ags and Konsole templates (with their `config.toml` entries), `foot/foot.ini`, `thorium-flags.conf` and `thorium` in `KOOMPI_BROWSER_CONFIG_DIRS`, `koompi/assets/koompi{,-light}.png`, the noop migration, `install_cli_compat`, `kde-material-you-colors` with `[templates.wallpaper]` and `templates/wallpaper.txt`.
- **B14, B24, D8** `diagnose` (end-4's, offers to upload to 0x0.st) with the `health` and `status` aliases; `koompi doctor` stays the one.
- **B205, B209, B210** `previous_dependencies.conf`, `outdate-detect-mode`, `sdata/deps-info.md` (and its link at `sdata/README.md:10`; `README.md:171` is W1R's), `sdata/dist-arch/README.md`.
- **B200, B202-B204** the PKGBUILDs nothing builds or installs: `koompi-bibata-modern-classic-bin` (installed on the founder's machine: add it to `arch_drop_deprecated` as B200 says, after proving nothing sets Bibata as a cursor), `koompi-sd`, `koompi-desktop`, `koompi-desktop-experience`, `koompi-oem` (with `koompi-factory-reset`'s OEM branch and the test's OEM case, B204 and C-I2).
- **B206-B208, B211** unused package entries: go-yq, wget, ttf-rubik-vf, libportal-gtk4, runtime cmake; qt6-virtualkeyboard, -sensors, -quicktimeline, -tools, kirigami; gtk4, libadwaita, libsoup3, clang in koompi-python (B208 is "likely": prove each). A package a user already has stays installed; say so.
- **B301, B302, B309, B311, B319** in `dots/.config/hypr/`: about 45 dead layer-rule lines, rules for apps KOOMPI does not ship, `GTK_MODULES` naming a module never installed, the "Some fix idk" duplicate env import. **E48** the `Super+Alt+K` bind to `kiri-gui`, which `koompi-kiri` does not build: say whether `hypr/custom/` is seeded once or replaced on update, because the founder has a hand-installed `~/.local/bin/kiri-gui` and uses this bind's file.
- **B10, B11** `xdg-desktop-portal/hyprland-portals.conf` and the kdeconnect D-Bus override: "likely dead and shadowed". Prove it or leave it.

## Yours

`sdata/**`, `setup`, `install.sh`, `diagnose`, `dots/**` outside `dots/.config/quickshell/`, `dots-extra/**`, the tests of these. `sdata/README.md`.

## Not yours, though close

- `wallpapers/build-tarball.sh` (B17), `dots/.local/bin/koompi-update` (B25), `koompi-hw-match` and `sdata/hardware/koompi/` (kept for the Omarchy plan's G16): stay.
- Part 3 stays as it is: the KDE edition PKGBUILDs (16, B201); branding, Plymouth, the GRUB theme, the swipe plugin and the packaged route's metas (15, B213-B216); kitty, fish, starship and foot as packages, terminal binds and `koompi update`'s terminal (13), so B3 and B7 delete only those two files; the fallback binds and `fuzzel-emoji.sh` (14); `snip_to_search.sh` and the Google Lens bind (12); test binds (11); `koompi windows` and `Super+Shift+Space` (2); duplicate chords (6). Every B ID not listed above is a later wave.
- `system.sh` lines that build W1N's deleted crates, and C-G9's comment there, are W1N's; your B29 fix is in the same file, so keep your hunk to the subshell.

## Proof the lead will want

- `tests/test_setup*`, `test_install*`, `test_migrat*`, `test_arch_*`, `test_hypr*`, `test_keybind*`, `test_bar_keys.sh`, and every test that greps a path you touch.
- The Hyprland config still loads clean: a `hyprshot.sh` run of your worktree with `run:hyprctl configerrors` captured, and the bind list before and after (only E48's bind gone).
- `./setup update --only-files` in a throwaway HOME (the existing setup tests show how), showing what an existing user's HOME keeps and loses.
- For each package entry removed: that no file in the package's installed set is used (`pacman -Ql` read-only where it is installed here).
