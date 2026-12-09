# Upstream and credit

KOOMPI Desktop is a full fork of **[illogical-impulse]**, the Hyprland dotfiles by **end-4** (<https://github.com/end-4/dots-hyprland>).
It started as a copy of that work in June 2026, and its first shape was end-4's: the shell, its widgets and its services.
We are grateful for it.

Since then KOOMPI Desktop has gone its own way.
Nothing has been ported from end-4 since the fork, and nothing is tracked: KOOMPI designs, builds and maintains the desktop here.

[illogical-impulse]: https://github.com/end-4/dots-hyprland

## What we started from

- **The fork point** is `614f02e6` (2026-06-03) in the pre-restart history.
  The last end-4 commit in it is `3cb611c04` (end-4 `main`, 2026-05-29); the five commits after it are KOOMPI's first: the KOOMPI logo on the bar, an automatic monitor scale, a hypridle fix, and the fingerprint setup with the one-line installer.
- **The shell** was end-4's Quickshell configuration, `ii`:
  the bar and the vertical bar, the left and right sidebars, the overview, the dock, the notification popups, the on-screen display, the lock and session screens, the cheatsheet, the region selector, the on-screen keyboard, the screen translator, the wallpaper selector, the welcome window, Settings, the widget library, the services under all of it, and the Material You colour pipeline.
- **Around the shell** came end-4's Hyprland configuration in Lua (`hyprland.lua` loading `hyprland/`, then the user's `custom/`), `setup` and `sdata/`, the matugen templates, the hyprlock and hypridle configs, and the translation files and their tools.
- **The renames** from `ii` to `koompi` (the config directory, `modules/`, the `~/.config/illogical-impulse` state directory, the metapackages) were made in the pre-restart history, so inherited files sit at `modules/koompi/...`.
- **The history is not shared.**
  This repository restarted from one root commit, `7304e6bdf` (2026-07-29), so none of end-4's commits are in it.
  The full pre-restart history, end-4's commits and KOOMPI's with the renames recorded, is kept read-only at <https://github.com/koompi/koompi-desktop-history>.
- **The one submodule**, `modules/common/widgets/shapes`, is end-4's [rounded-polygon-qmljs](https://github.com/end-4/rounded-polygon-qmljs), used as it is.

## What is KOOMPI's own

Counted on 2026-12-09 against end-4's shell at the fork, file by file: 577 of its 902 files are gone or moved, and the dock, the left sidebar, the notification popups and the on-screen display are gone entirely.
Of the 700 files the shell has now, 375 are new or moved, 222 began as end-4's and have been changed, and 103 are still end-4's byte for byte, most of them small widgets in `modules/common/widgets`.

Built here:

- **The bar** (`modules/koompi/bar`): one material with the surfaces that hang from it (`BarHungShape.qml`), the KOOMPI logo as the one button, the app's own menus in the bar, and a keyboard walk along it.
- **The island** (`modules/koompi/island`): the live strip under the bar's centre, with Now Playing, Day, Timer, Ask and Translate, and the peek that replaced the on-screen display and the notification popups.
- **The right panel** (`modules/koompi/sidebarRight`, `modules/koompi/controlCenter`).
- **One search** (`modules/koompi/launchpad`, `services/launcherSearch`): apps, windows, settings, files, sums and the web, from one field under the logo.
- **The overview** (`modules/koompi/overview`), worked entirely from the keyboard.
- **The assistant**: the Intelligence window with approval cards and memory (`modules/koompi/aiChat`, `modules/koompi/intelligence`), its providers and tools (`services/ai`), and its Settings pages.
  Its message view began as the AI chat in end-4's left sidebar.
- **The session**: `koompi-session`, which starts Hyprland and brings the desktop back after a crash.
- **The services in Rust**: `koompi-shelld` and its crates in `shell-services/` (Hyprland, network, power, brightness, Bluetooth, media, lyrics, the session), and the global menu in `globalmenu/`.
- **The CLI and the installer in Zig**: `koompi` (`cli/`) and the ISO's installer (`installer/`), over the archiso profile and the archinstall engine in `sdata/dist-arch/iso/`.
- **And the rest**: the tour, the one fixed palette (`scripts/colors/palette.json`), the packages in `sdata/dist-arch/`, the Hyprland gesture plugin in `plugins/`, the tests in `tests/`, and the manual in `docs/manual/`.

Still end-4's, and kept because they work:
most of the widget library and the helpers under `modules/common`, the region selector, the on-screen keyboard, the screen translator, the wallpaper selector, the polkit prompt, the welcome window, many of the services in `services/`, the colour pipeline (`switchwall.sh` and the matugen templates, now fed one fixed palette instead of the wallpaper's colours), and the hyprlock and hypridle configs.

## Licence

end-4/dots-hyprland is GPL-3.0, and so is KOOMPI Desktop (`LICENSE`).
A fork of GPL-3.0 code stays GPL-3.0; that is by design, not an obstacle.
Nothing here relicenses an inherited file.

## Crediting end-4

The credit stays where people can see it.
Keep it when you change these places:

- this file;
- the README's opening lines;
- Settings > About: "Started from illogical-impulse by end-4, with thanks", linked, and a Support end-4 button;
- the welcome window's Support end-4 button.

## Copying from upstream

There is no porting: end-4's changes are not reviewed as they land, and with no shared history a merge cannot work.
If one end-4 change is worth having, take it as you would from any GPL-3.0 project:

```sh
git remote add end-4 https://github.com/end-4/dots-hyprland.git   # once
git fetch end-4
git log --oneline 3cb611c04..end-4/main -- <upstream/path>  # what changed upstream since the fork
git show <commit>                                            # read the one you want
```

Apply it by hand where it belongs here (upstream's `quickshell/ii/modules/ii/...` is `quickshell/koompi/modules/koompi/...`), and name the source in the commit message: `from end-4/dots-hyprland <commit>`.
The licence is the same, so no notice file is needed.

Code from any other repository follows [`licenses/README.md`](licenses/README.md): a licence notice in the file and a copy of the licence under `licenses/`.

## Supporting end-4

If KOOMPI Desktop is useful to you, end-4's work is part of why: <https://github.com/sponsors/end-4>.
