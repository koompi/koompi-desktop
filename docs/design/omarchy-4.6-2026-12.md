# Omarchy 4.6 against KOOMPI: what we take, what we refuse

Status: **decided**, 2026-12-09. This study replaces `omarchy-gap-2026-11.md`, which compared against Omarchy 4.5; that file stays as the record of its time.
Claude decided after Fable's review, on Rithy's instruction that nothing should wait on him ("Nothing needs to be decided on me"). Rithy can overrule any line.
The order of the work is in `docs/roadmap.md`; this page holds the evidence and the reasons.

Sources:
- Omarchy's repository (github.com/omacom/omarchy), from `v4.5.0` (2026-11-04) to `quattro` at `e828d50c0` (2026-12-09).
  That range includes `v4.6.0` (2026-12-04) and 186 commits after it.
- The 4.6 release notes and the English manual.
- Our tree at `d9d127488`.

Two research passes did the reading: one listed Omarchy's changes, the other compared the shells screen by screen. Claude checked their key claims in both codebases; the commits cited below were opened.

## What changed at Omarchy in four weeks

About 1,000 pull requests went in. The ones that matter to us:

- **Shell.**
  - A dock on every workspace ("Auto Dock", `5742de23c`), and title bars on floating windows everywhere (`eb3bc1d86`).
  - A clear bar with a contrast "mist" behind it.
  - A still image held over the screen while the shell restarts (`shell/restart-cover.qml`, #20786).
  - Notifications are held on a display that shows a fullscreen window (#20587), and Do Not Disturb lets through only a short list (`docs/notifications.md`).
  - Clipboard history: Enter pastes into the app you were in, and copies from password managers are skipped.
  - The power key opens their System menu, with logind told to ignore it.
  - Displays: resolution, rotation and Extend/Mirror, with settings keyed to the physical monitor instead of its port (#17166).
  - The power panel shows battery health and a 24-hour history.
  - The audio panel has a volume per app.
- **Idle.** Their idle service now owns `org.freedesktop.ScreenSaver`, so a playing video holds off the screensaver (`5cf57afc6`). That closed their top issue, #6475.
- **Boot and install.**
  - systemd-boot, with a boot entry per snapshot, each pinned to its own boot image (`c3108ac42`).
  - Secure Boot, opt-in, under their own certificate authority.
  - Every install is encrypted.
  - TPM unlock, only on `quattro` after 4.6 (`415a76c0a`).
  - greetd with a Quickshell greeter, and their own unlock splash in place of SDDM and Plymouth. Since 4.6 this is the largest cluster of bug reports.
- **Apps.** Their own C++/Qt apps: Folio for files, Omaview for images and video, Plain for text, and two that generate media locally. Chrome is the default browser.
- **AI.**
  - An agents panel showing what subscriptions cost.
  - Local models in Podman, shared over the tailnet.
  - On `quattro`, a voice assistant that runs the default agent with no approval prompts (`4470ca3ab`).
- **Memory.** Tuning for Quickshell and lazy overlays. Against that, a hidden, prewarmed browser (about 300 MB) and open reports of a cache leak in the shell (#22563).
- **Unchanged at Omarchy:**
  - no visual Alt+Tab and no overview;
  - no kinetic scrolling and no saved layouts;
  - no VPN screen beyond Tailscale;
  - GTK4/libadwaita apps still don't follow the theme (#7557);
  - workspaces are still renumbered when a monitor drops out (#16328).

## Where KOOMPI is ahead, and how a regression would show

| Lead | We lose it when |
|---|---|
| One material hung from the bar (`BarHungShape.qml`) | a new surface brings its own fill, shadow or hairline |
| One launcher under the logo | a second grid or menu chord appears |
| The overview (`Super+Tab`), fully by keyboard | `Super+Tab` cycles desks, or the overview needs a mouse |
| The global menu and window actions in the bar | Qt apps lose their menus after a shell restart (open: roadmap phase 3) |
| The island as the one live strip | a peek draws over an open island, or chips push the desks off centre |
| Settings with keep-or-revert, and a scale chosen for viewing distance | a display change applies with no revert |
| An assistant with approval cards and a local model by default | any mode that acts without approval |
| Khmer on the lock screen, in OCR, dictation and translation | the lock forces the first layout, or Khmer text is cut off |
| Contrast and motion held by tests | those tests are skipped |

## Taken

Each item names the surface it lives on and what it replaces, so there is still one way to do it.
Sizes: S is a day or less, M a few days, L a week or more.

| Item | Size | Where it goes | Why, and the code fact behind it |
|---|---|---|---|
| The power key opens the session screen | S | logind drop-in `HandlePowerKey=ignore`, shipped by setup and the package, plus one bind | Nothing handles the key today: no `HandlePowerKey` and no `XF86PowerOff` in `dots/`, `sdata/` or `installer/`, so logind's default powers off on a tap. It uses the same session screen as the logo's power entry, so it adds no door. Installing it on the live machine needs sudo. |
| Clipboard: Enter pastes into the app you were in; password-manager copies are never stored | S | the `;` scope of the one search | Enter only copies today (`ClipboardRows.qml:53-56`), and the plain `cliphist store` watch keeps everything (`execs.lua:21-22`). Paste with Shift+Insert, which also works in terminals. Shift+Enter keeps copy. |
| Notices held on a display that shows a fullscreen window, and Do Not Disturb that lets through only a list | S | `services/notice-rules.js`, the island's peek | Today `peeks()` lets any critical notice through Do Not Disturb and has no fullscreen hold. The list: our own confirmations, the session, and alarms. |
| A test that a playing video holds off the screensaver, the lock and DPMS (B6) | S | `tests/` | hypridle honours D-Bus inhibits (`ignore_dbus_inhibit` unset), but nothing proves it. |
| `session.slice` kept out of swap, with a guaranteed share of memory | S | systemd user config | No slice tuning exists. The terminal OOM kills on record are this failure. |
| Display rules keyed by make, model and serial, with a one-time `monitors.lua` migration | M | Settings > Displays and `koompi-displays` | Rules are keyed by port today, which is the HDMI-A-1 trap in the roadmap's next-session item. |
| Resolution, rotation and Extend/Mirror, under the existing keep-or-revert | M | Settings > Displays | This closes November's G3. It is built in the current tool and moves to `koompi-shelld` with phase 5. |
| Per-app volume, listed only while an app plays | S to M | the Sound list in the right panel | No per-app volume exists (`CcSoundPage.qml`, `SoundConfig.qml`). |
| Capture: gpu-screen-recorder with wf-recorder as fallback, and QR decode (G13) | S each | commands in the search | Hardware encoding matters most on weak laptops. A decoded QR goes to the clipboard, not to its history. |
| LocalSend (G4), and a wallpaper pack (G9) | S each | packages, Wallpaper | The firewall already opens LocalSend's port. Built 2026-12-12: ten wallpapers ship, placed once into Pictures/Wallpapers. |
| WezTerm on the fixed palette, dark and light (G8) | S | `dots/.config/wezterm/wezterm.lua` | It still draws `#00ff66` on `#020403` (`wezterm.lua:34-38`), which is neither the palette's green nor any light mode. |
| Formats (dates, numbers, money) and a font per language, Khmer first | S | Settings > Language | Nothing sets `LC_TIME` and its siblings today. Rule 5: no truncated Khmer. |
| Letter hotkeys bound by physical key position | M | `keybinds.lua` | Number keys already use raw keycodes (`docs/navigation.md:338`). Check every bind under the kh layout before changing them. |
| A still image over the screen while the shell restarts | S | the shell, with self-healing H1 | Today the bar vanishes and windows resize twice. It must come back locked if the screen was locked. |
| A "Go back" list of snapshots, with Factory Reset beside it | M | Settings > Updates | `koompi snapshot` stays as the same action from the terminal. It depends on snapshots working (H2). |
| Try their Quickshell memory tuning and lazy overlays | S to try | N7 | Keep only what the measurement backs. |
| Later: "Copy code" on a verification-code notice; Wi-Fi QR share with the VPN work (G15); OEM first boot (G17); Secure Boot and TPM unlock (B5); battery health as one line on the Battery page | S to L | | |

Already ours, not taken again: a charge limit (`CcBatteryPage.qml:60`, "Limit charging to N%").

## Refused, with the rule each breaks

- **The dock and floating title bars:** one way (rule 2), and tiling first. Our dock was removed on 2026-12-05 (`05b7b5af5`). The founder asked for one again on 2026-12-17: a new dock, an island at the bottom edge that stays out of the way until called (`modules/koompi/dock`).
- **A clear bar with a computed mist:** one surface (rule 1). We have one fixed palette, and contrast is held by tests rather than computed at runtime.
- **greetd, their greeter and their unlock splash:** felt detail (rule 5). It is their largest bug cluster; we keep SDDM and Plymouth.
- **A separate visual Alt+Tab:** one way (rule 2). `docs/navigation.md:325` makes the overview the place to pick a window. If newcomers need it, a held Alt+Tab opens the overview in recent order (later, M). This rewrites November's G14.
- **`Super+L` cycling layouts per desk (G10):** defaults over options (rule 4).
- **Their app suite, and Folio as the system file chooser:** one way (rule 2).
- **A hidden, prewarmed browser:** felt detail and our 4 GB floor. It costs about 300 MB.
- **Voice that runs agents without approval, and an agents panel showing spend:** approval cards are our lead, and there is one assistant.
- **Tiny mode, a 24-hour power history, a camera tuning panel, three charge modes:** defaults over options (rule 4).
- **Fifty languages and regional editions:** felt detail (rule 5). Khmer and English, done fully, come first.
- **Plugins placing widgets on the bar (G19):** the logo is the one button to learn (rule 3).
- **Named themes (G7):** void since the fixed palette.
- **One popup per bar icon, actions on right-click and middle-click, a menu tree with hidden Alt and Ctrl rows:** one way and plain words (rules 2 and 3).
- **Universal `Super+C/V/X` (G18):** one way (rule 2). `Super+V` already opens clipboard history, and `Super+C` and `Super+X` open apps.
- **`Super+/` stepping the scale:** felt detail (rule 5): it jumps and has no revert. `Super+/` is our cheatsheet.

## How their boot changes our snapshot plan

**We keep GRUB, grub-btrfs and snapper.**
Omarchy built a separate boot store because systemd-boot cannot read btrfs from the EFI partition and Secure Boot ignores an external command line (the header of `bin/omarchy-boot-sync`).
GRUB reads snapshots directly, and `installer/src/post_install.sh` already wires it.

**We take one idea from them: a snapshot must boot the kernel it was taken with.**
That holds only if `/boot` lives inside `@`. Where archinstall puts it is unchecked, so this is the first check of self-healing H2.

**The order changes in one place.** A snapshot around every update, on the git route, moves ahead of phase 3:
- N5 changes every reload and update path, and the only machine updates from git, so the safety net comes first.
- Turning snapper on for the live machine is one sudo step for Rithy.
- The ISO's snapshots and automatic rollback stay in phase 4.

**Secure Boot and TPM wait for the signed repository.** Signing needs the key that phase 4 decides, and Omarchy still has no Microsoft shim. That is the point to look at systemd-boot and unified kernel images again.
