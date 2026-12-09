# Roadmap

Written 2026-12-09. It gives the order of the next work and the reason for it.
The open lines themselves are in `~/.config/koompi/TODO.md`, and closed ones move to `DONE.md` beside it.
Each phase below points to the plan that holds its detail; this page only sets the order.
Update it when a phase closes or a decision changes the order, not per commit.

## Where it stands

- **One machine runs KOOMPI Desktop**: the founder's, which updates from its own checkout of `dev`.
  `main` is what `install.sh` and the ISO's first boot clone, so it is what future machines get.
  A one-way change (a rename, packages only, no shell copy in the home) costs one migration now; it will cost one per laptop once machines ship.
- **Branches**: `dev` for work and `main` for installs, nothing else (2026-12-09).
  The 65 branches removed that day are in `~/.tmp/koompi-branches-2026-12-09.bundle`.
- **Native code** (`docs/design/native-build-plan.md`): N1 is done, the global menu daemon in Rust. N2 to N7 are open.
  `koompi-shelld` is built only by `./setup` into `~/.local/bin`; no package builds it.
- **Packaging**: everyone installs from git through `./setup`. The signed `[koompi]` repo is a skeleton (`build-packages.yml`), and its signing key and host are undecided.
  The two routes disagree: `./setup` never builds the swipe plugin, and the packages never build `koompi-shelld`.
- **ISO**: released 2026-10-31 and tested in a VM only.
- **Global menu**: Qt apps on Wayland have menus, and a window opened at a closed window's address is probed again (`98c098711`).
  Two causes are still open: a Qt app started while the registrar is down never exports a menu, and GTK3 menubars on Wayland are not found.
- **Displays**: since 2026-12-09 a display that no rule names gets a scale for its size and viewing distance (`hypr/hyprland/display_scale.lua`): a 40-inch 4K screen 150%, a 55-inch TV 200%, while a laptop or desk monitor keeps what "auto" gave it.
- **Upstream**: `UPSTREAM.md` and About still call the shell "not original work" with a "small divergence". Nothing has been ported from end-4 since the fork point (2026-06-03).

## Decide first

Fable reviewed seven decisions on 2026-12-09, and its recommendations are below. Rithy has not answered them yet.

| # | Decision | Recommended | Needed before |
|---|---|---|---|
| 1 | Full fork from end-4, with no more porting? | Yes. Write it down and keep the GPL-3.0 credit. | Phase 1 |
| 2 | Does the shell get its own name? | One name people read, "KOOMPI Desktop", in place of "KOOMPI DE", "KOOMPI Hyprland" and "KOOMPI HD". Rename the paths too only if wanted, and do it now while one machine needs the migration. | Phase 1 |
| 3 | `./setup` after packaging? | Packages are the only route for users, and `./setup` stays as the developers' route. | Phase 4 |
| 4 | An AI engine daemon in Rust, shared with Bon? | Not now, and not shared: Bon uses each provider's own agent (ACP). Revisit after packaging; if anything is shared, the memory daemon and the credential broker. | Later |
| 5 | An editable copy of the shell in each `~/.config`? | The package owns it. `koompi-migrate` overwrites the copy on every update anyway; `config.json`, `hypr/custom/` and plugins stay the ways to customise. The Hyprland config needs its own answer. | Phase 4 |
| 6 | The displays tool in Rust? | Yes, later, inside `koompi-shelld`. It holds a pending change and a keep-or-revert timer, which makes it a service, so "Zig for tools" is not broken. | Phase 5 |
| 7 | Pin Quickshell, or follow Arch? | Follow Arch through a KOOMPI repo of tested Arch snapshots, so Qt and Quickshell ship together. A pin was tried on 2026-09-30, and it left every login without a shell. | Phase 4 |

Other plans have their own open decisions: self-healing D1 to D6 (`docs/design/self-healing-2026-12.md`), KOOMPI Connect D1 to D8 and Bon D1 to D7.

## Phase 1: say it is ours (small, now)

- Declare the fork in `UPSTREAM.md` and the About page once decision 1 is made, and keep the credit to end-4.
- Use one name wherever people read it (decision 2).
- Khmer: give a key to every string `Translation.tr` cannot see today (strings passed as a variable, keybind descriptions, and the key `ResearchService.qml` builds with `+`), then translate `km_KH`, 1521 keys (`docs/agents/translations.md`).

## Phase 2: one build, and the services in the package (N2, N3, N4)

- N2: one Cargo workspace (`shell-services/*` and `globalmenu/*`), a pinned toolchain and a stripped release profile, and the Zig floor for the CLI.
- N3: a package builds `koompi-shelld` and the menu daemon, and QML finds them by either route.
- N4: delete `audiod` and the crates nothing uses.
- Done when `makepkg` in a clean chroot builds every native binary and a nested session started from the package has `shelld` and the menu. The native plan puts this at 2 to 3 days.

## Phase 3: the services outlive the shell (N5, with self-healing H1)

- `koompi-shelld` becomes a systemd user service on a socket in `$XDG_RUNTIME_DIR`, with the menu registrar inside it (decision D2 of the native plan).
  This is the real fix for the menu still missing from a Qt app started while the shell restarts or before it is up.
- The shell restarts itself after a crash (H1). Today a crash after its first 15 s leaves no bar, notifications or password prompt until the next login.
- Guards: `test_update_*`, `test_hyprland_service`, `test_lock_survives_restart`. Deploy only with the founder's word and never while the screen is locked.

## Phase 4: packages for users (ISO plan phase 1, decisions 3, 5 and 7)

- The signed `[koompi]` repo, built by CI, with Arch snapshots promoted only after the suite passes on them.
- Packages are the only route for users. The package owns the shell, and this machine's copy in `~/.config` goes in one migration, with a backup.
- After this machine's last git-route update: remove the code kept for other installs (the `prod-hd` handling in `sdata/install/update.sh` and the old migrations).
- Snapshots around every update, and a rollback when the check after it fails (self-healing H2, Omarchy gap G1). Today snapper is never set up.

## Phase 5: push, don't poll (N6, N7)

- N6: the services send changes to the shell instead of it asking on timers. The aim is at most 2 forks a minute from an idle shell, from about 61.
- The displays tool moves into `koompi-shelld` (decision 6).
- N7: find where the shell's 406 MB goes, and give the three largest consumers a job each.

## Alongside, any time

- The "Fix" list in `TODO.md`, including GTK3 menubars on Wayland (the daemon could probe a pid for `/org/appmenu/gtk/window/<n>` as it does for Qt).
- The Omarchy gap plan's first wave (`docs/design/omarchy-gap-2026-11.md`): G1 snapshots, G4 LocalSend, G8 a themed WezTerm, G9 wallpapers, G13 QR and hardware recording, B6.
- CI's Tests workflow back on (self-healing I1, a Rithy-decides line), plus a nightly suite that does not run on the founder's machine.

## Later

- The two Python input daemons in Rust (the remote desktop portal and touch gestures), which also start KOOMPI Connect (`docs/design/koompi-connect-plan.md`).
- The Python image and colour helpers in Rust, so Python leaves the package.
- The update and migrate scripts, which packaging mostly shrinks; decide after Phase 4.
- The AI engine (decision 4), Bon (`docs/design/bon-plan.md`), and installer C (`docs/design/koompi-os-iso-plan.md`).

What stays as it is: the QML UI (where the design lives), the Hyprland Lua config, the Zig CLI and installer, the C++ gesture plugin and most of the bash tools.

## Next session starts here

1. On the live machine: close a window, open a Qt app (Dolphin, Kate) and check the bar shows its menu; connect the 40-inch screen and check it comes up at 150%.
   The HDMI-A-1 rule in `~/.config/hypr/monitors.lua` (1920x1080, scale 1) names that port, so a screen plugged in there keeps scale 1 until Settings saves a new layout with it connected.
2. Ask Rithy for decisions 1 and 2, then rewrite `UPSTREAM.md` and About to match.
3. Plan N2 and N3 as one campaign in `.work/`. N5 follows, and it carries H1; Rithy is taking up the self-healing plan the week of 2026-12-14.
