# Roadmap

Written 2026-12-09. It gives the order of the next work and the reason for it.
The open lines themselves are in `~/.config/koompi/TODO.md`, and closed ones move to `DONE.md` beside it.
Each phase below points to the plan that holds its detail; this page only sets the order.
Update it when a phase closes or a decision changes the order, not per commit.
Decisions here are made by Claude after consulting Fable, on Rithy's instruction that nothing waits on him (2026-12-09). Each says so, and Rithy can overrule any of them.

## Where it stands

The road from here to an installable KOOMPI OS 1.0 is reviewed in `docs/design/koompi-os-1.0-2026-12.md` (2026-12-13): packaging, updates, rollback and hardware before features. Its decisions marked Rithy are open.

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
- **Global menu** (like a Mac's, built and deployed 2026-12-12/13): every app has a bold App menu (About, Hide, Quit) and a Window menu; an app with no menu of its own gets File, Edit, View and Help (terminals without Undo, Cut, Select All); Chrome and Electron hand over their real menus through our Hyprland plugin `plugins/koompi-appmenu` (KDE's appmenu protocol); the daemon is a user service (`koompi-global-menu.service`, the menu half of N5) that starts before login apps and outlives the shell. Still open: GTK3 menubars on Wayland.
- **Displays**: since 2026-12-09 a display that no rule names gets a scale for its size and viewing distance (`hypr/hyprland/display_scale.lua`): a 40-inch 4K screen 150%, a 55-inch TV 200%, while a laptop or desk monitor keeps what "auto" gave it.
- **Upstream**: `UPSTREAM.md` and About still call the shell "not original work" with a "small divergence". Nothing has been ported from end-4 since the fork point (2026-06-03).
- **Against Omarchy**: Omarchy 4.6 (2026-12-04) was studied on 2026-12-09. What we take and what we refuse is decided in `docs/design/omarchy-4.6-2026-12.md`.

## Decisions

Decided 2026-12-09 by Claude with Fable. They were first put to Rithy, and then made on his instruction that nothing should wait on him.

| # | Question | Decision | Phase |
|---|---|---|---|
| 1 | Full fork from end-4, with no more porting? | Yes. `UPSTREAM.md` and About say so, and keep the GPL-3.0 credit to end-4. | 1 |
| 2 | The shell's name | "KOOMPI Desktop" wherever people read it. "KOOMPI DE", "KOOMPI Hyprland" and "KOOMPI HD" go from strings, and the ISO artifact is renamed at its next build. Paths are not renamed: they already say `koompi`. | 1 |
| 3 | `./setup` after packaging? | Packages are the only route for users. `./setup` stays as the developers' route. | 4 |
| 4 | An AI engine daemon in Rust, shared with Bon? | Not now, and not shared: Bon uses each provider's own agent (ACP). Revisit after packaging. If anything is shared, it is the memory daemon and the credential broker. | Later |
| 5 | An editable copy of the shell in each `~/.config`? | No: the package owns the shell. For Hyprland, the package ships the defaults; `~/.config/hypr/hyprland.lua` becomes a short stub that loads them and `custom/`; `monitors.lua` stays the user's state. | 4 |
| 6 | The displays tool in Rust? | Yes, inside `koompi-shelld`, in phase 5. Its next features (monitor identity, resolution, rotation, mirror) are built now in the current tool and ported then. | 5 |
| 7 | Pin Quickshell, or follow Arch? | Follow Arch through a KOOMPI repo of Arch snapshots that passed the tests, so Qt and Quickshell ship together. A pin tried on 2026-09-30 left every login without a shell. | 4 |

Decided 2026-12-15 by Claude with Fable, after Rithy asked whether Ask (`Super+O`) could run on Hermes Agent or ZeroClaw:

| # | Question | Decision | Phase |
|---|---|---|---|
| 8 | Replace Ask's runtime with Hermes Agent or ZeroClaw? | Neither, and neither behind Ask's window. Hermes is Python and Node. ZeroClaw is Rust and in Arch `extra`, but it would bring a second memory, cron, approval system and dashboard, and its own prompts would swamp the 1461 bytes of tools gemma4-e4b takes. Ask's approvals, trust ledger and desktop tool stay. ZeroClaw may come later as an optional ACP agent, as Bon plans for agents, never the default. Decision 4 stands. | Later |
| 9 | One local model for Ask, Kiri and the to-do | The socket-activated `litert-lm` proxy on `127.0.0.1:9379` is the one local endpoint. Kiri's grammar cleanup is off on the founder's machine, but its default still names LM Studio (`cleanup_base_url` in `~/.config/kiri/settings.toml`, set by Kiri itself, not this repo): Kiri's own default should become 9379 before cleanup is offered, so the machine never holds two or three models. | 1 |
| 10 | Where the to-do lives | `koompi-todo` (`shell-services/todo`, Rust) owns `todo.json`, reads lines, keeps the order and sends the reminders from its own user unit, never from an agent's cron: they must fire with no model loaded and the shell down. Ask reaches it through a compact `todo` tool; `koompi-todo mcp` serves the same tool to other agents over stdio, built but in no agent's MCP config yet. Built on 2026-12-15 (branch `smart-todo`). | 1 |

Still open in other plans: self-healing D1 to D6 (`docs/design/self-healing-2026-12.md`), KOOMPI Connect D1 to D8, Bon D1 to D7.

## Next: the December wave

All of it is small, testable in the repository, and fixes something a user meets in the first week. The reasons are in `docs/design/omarchy-4.6-2026-12.md`. Build it in this order:

Items 1 to 6 were built, deployed to the live machine and pushed on 2026-12-10 (`34851beba`), items 7 and 8 on 2026-12-12, item 9 later that day (`89efe8c11`). What Rithy still tries on the machine is in `~/.config/koompi/TODO.md`.

1. Done: **The power key opens the session screen.** Today a tap powers the machine off and loses work: nothing handles the key, so logind's default applies. Ship a logind drop-in with `HandlePowerKey=ignore`, plus one bind. Installing it on the live machine is a sudo step for Rithy.
2. Done: **Say it is ours** (decisions 1 and 2): rewrite `UPSTREAM.md` and About, and use one name in strings.
3. Done: **Clipboard:** Enter pastes into the app you were in, and Shift+Enter copies. Copies from password managers are never stored.
4. Done: **Notices:** none peek on a display that shows a fullscreen window, and Do Not Disturb lets through only a short list.
5. Done: **A test that a playing video holds off** the screensaver, the lock and DPMS (B6).
6. Done: **`session.slice` protected**, so a memory-hungry job is not what takes the desktop down. Built as CPU weight and MemoryLow rather than no swap: swap here is zram, and pinning the session in RAM would make the shell what a system-wide OOM picks.
7. Done 2026-12-12: **Going back from a bad update, on the git route** (self-healing H2's first half, moved ahead of phase 3). Re-planned 2026-12-12 by Claude with Fable: this machine's root is ext4, so snapper cannot run here.
   - After every `koompi update`, a check: Hyprland has no config errors and the shell answers. If it fails, the desktop's files are reinstalled from the last commit that passed, `config.json` is put back, that commit is held until the checkout moves past it, and one notice says so. `koompi update --back` does the same by hand. Packages and the sudo steps are not undone.
   - On a btrfs install with snapper, `koompi update` also takes snapper's pre-update snapshot, as the packaged route already does.
   - The ISO's `/boot` is a FAT32 ESP outside `@`, so a snapshot booted after a kernel update would meet the wrong modules. Moving the ESP to `/efi` with `/boot` inside `@` (gated on an encrypted run of `iso-install-test.yml`) goes to phase 4, with the rest of H2 on ISO installs.
8. Done 2026-12-12: **Displays:**
   - `koompi-displays` has keyed new rules by the display's description (make, model, serial) since 2026-10-08. What is left is a one-time migration of rules written before that: a port rule becomes the description of the display on that port when that display is connected and the rule is its native mode, and is dropped otherwise, so `display_scale.lua` decides. This removes the HDMI-A-1 trap below; a screen whose rule is dropped is placed once more by hand.
   - Resolution, rotation and Extend/Mirror in Settings > Displays, under the existing keep-or-revert: one Extend/Mirror choice when two or more displays are on, resolution as a short list with the native mode marked, rotation for external displays.
9. Done 2026-12-12: **Smaller items** (WezTerm keeps the founder's own `wezterm.lua`; `term15` in `palette.json` is still white, for foot and the rest):
   - per-app volume in the right panel's Sound list;
   - gpu-screen-recorder, with wf-recorder as fallback;
   - QR decode;
   - LocalSend;
   - WezTerm on the fixed palette, dark and light;
   - a wallpaper pack.

## Phase 1: say it is ours

- The fork and the name: item 2 of the December wave.
- Khmer moved to the last phase (Rithy, 2026-12-12).
- Letter hotkeys bound by physical key position, as number keys already are (`docs/navigation.md:338`). Check every bind under the kh layout first.

## Phase 2: one build, and the services in the package (N2, N3, N4)

- N2: one Cargo workspace (`shell-services/*` and `globalmenu/*`), a pinned toolchain and a stripped release profile, and the Zig floor for the CLI.
- N3: a package builds `koompi-shelld` and the menu daemon, and QML finds them by either route.
- N4: delete `audiod` and the crates nothing uses.
- Rust where possible (Rithy, 2026-12-12): once both routes build the workspace, new programs go in it, and the shell's supervisor (H1, a loop in `start_shell.sh` since 2026-12-12) moves into Rust with a bash fallback for a missing binary.
- Done when `makepkg` in a clean chroot builds every native binary, and a nested session started from the package has `shelld` and the menu. The native plan puts this at 2 to 3 days.

## Phase 3: the services outlive the shell (N5; self-healing H1's restart was built ahead, 2026-12-12)

- `koompi-shelld` becomes a systemd user service on a socket in `$XDG_RUNTIME_DIR`, with the menu registrar inside it (decision D2 of the native plan).
  This is the real fix for the menu missing from a Qt app started while the shell restarts or before it is up.
- Built ahead, 2026-12-12: the shell restarts itself after a crash (H1), a supervisor in `start_shell.sh`.
- While the shell restarts, a still image holds the screen, so the bar does not vanish and windows do not resize twice.
- Done when, in nested Hyprland:
  - `qs` restarts while `shelld` keeps its pid and an app keeps its menu;
  - a restart shows the still image;
  - a restart while locked comes back locked.
- Guards: `test_update_*`, `test_hyprland_service`, `test_lock_survives_restart`. Deploy only with the founder's word, and never while the screen is locked.

## Phase 4: packages for users (ISO plan phase 1; decisions 3, 5 and 7)

- The signed `[koompi]` repo, built by CI, with Arch snapshots promoted only after the suite passes on them.
- Packages are the only route for users. The package owns the shell, and the Hyprland config takes the stub form of decision 5. This machine's copy in `~/.config` goes in one migration, with a backup.
- After this machine's last git-route update, remove the code kept for other installs: the `prod-hd` handling in `sdata/install/update.sh`, and the old migrations.
- Snapshots on ISO installs, with an automatic rollback when the check after an update fails (H2's second half, Omarchy gap G1). First the ISO layout: the ESP at `/efi` and `/boot` inside `@`, so a snapshot boots the kernel it was taken with. Gate it on an encrypted install in `iso-install-test.yml`, since GRUB must then unlock the disk; if that fails, encrypted installs keep `/boot` on the ESP and boot no snapshots.
- Settings > Updates gets a "Go back" list of snapshots, with Factory Reset beside it. `koompi snapshot` stays as the same action in the terminal.
- Boot stays on GRUB, grub-btrfs and snapper. SDDM and Plymouth stay too.

## Phase 5: push, don't poll (N6, N7)

- N6: services send their changes to the shell instead of it asking on timers. The aim is at most 2 forks a minute from an idle shell, down from about 61.
- The displays tool moves into `koompi-shelld` (decision 6).
- N7: find where the shell's 406 MB goes, and give the three largest consumers a job each. Try Omarchy's Quickshell memory tuning and lazy overlays, and keep only what the numbers back.

## Phase 6: Khmer, last (Rithy, 2026-12-12: "khmer keep it last")

- Give a key to every string `Translation.tr` cannot see today: strings passed as a variable, keybind descriptions, and the key `ResearchService.qml` builds with `+`.
- Translate `km_KH`, 1521 keys (`docs/agents/translations.md`).
- Add formats (dates, numbers, money) and a font per language, Khmer first, in Settings > Language.

## Alongside, any time

- The "Fix" list in `TODO.md`, including GTK3 menubars on Wayland: the daemon could probe a pid for `/org/appmenu/gtk/window/<n>` as it does for Qt.
- A nightly suite that does not run on the founder's machine (CI's Tests workflow has been back on since 2026-12-12, green on every push).

## Later

- The two Python input daemons in Rust (the remote desktop portal and touch gestures). They also start KOOMPI Connect (`docs/design/koompi-connect-plan.md`).
- The Python image and colour helpers in Rust, so Python leaves the package.
- The update and migrate scripts, which packaging mostly shrinks. Decide after phase 4.
- From the Omarchy study:
  - "Copy code" on a notice that carries a verification code;
  - a Wi-Fi QR share, with the VPN screen (G15);
  - OEM first boot (G17);
  - battery health as one line on the Battery page;
  - a held Alt+Tab that opens the overview in recent order, if newcomers ask for a switcher.
- Secure Boot and TPM unlock, after the signed repo. Look at systemd-boot and unified kernel images again then.
- The AI engine (decision 4), Bon (`docs/design/bon-plan.md`), and installer C (`docs/design/koompi-os-iso-plan.md`).

**What stays as it is:**
- the QML UI, which is where the design lives;
- the Hyprland Lua config;
- the Zig CLI and installer;
- the C++ gesture plugin;
- most of the bash tools.

**What we refuse from Omarchy, each with its reason:** see the study. The main ones:
- the dock;
- a clear bar with a mist;
- their greeter and splash;
- a separate Alt+Tab;
- layout cycling;
- their app suite;
- a prewarmed browser;
- voice without approval;
- bar widgets;
- named themes.

## Next session starts here

1. **On the live machine:** Rithy tries what `TODO.md` lists under "Rithy at the machine": the WAM with Mirror, a resolution and a rotation, `koompi update` twice then `koompi update --back --dry-run`, clipboard paste, notices over fullscreen, the shell outliving its terminal, the shell coming back after `kill -SEGV $(pgrep -x qs)`, per-app volume, recording with gpu-screen-recorder, Read QR code, LocalSend with a phone, the wallpapers, a video holding off idle, About, the global menu after a closed window, a 40-inch screen at 150%.
2. **The N2/N3 campaign**, the December wave being done (item 9 built and deployed 2026-12-12). N5 follows, carrying the restart still image (H1's restart itself was built and deployed 2026-12-12).
