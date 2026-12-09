# KOOMPI against Omarchy 4.5: what to build

Status: **superseded** on 2026-12-09 by `omarchy-4.6-2026-12.md`, which decides what is taken and refused. Kept as the comparison against Omarchy 4.5, written 2026-11-19.
Omarchy facts are from v4.5.0 "Quattro RS" (2026-11-05), its release notes and its 51-chapter manual (github.com/omacom/omarchy, branch `quattro`).
KOOMPI facts are from this tree at `6e2a427cd`, checked in the code, not the docs.
The August audit (`.work/archive/2026-08-25-maintainability-omarchy/OMARCHY-AUDIT.md`, O01–O35) compared against Omarchy 3; most of it has landed (command tree in Search, zram/oomd, lid lock, hardware layer, update badge, restart checks, mode indicators, hibernation, fingerprint setup, factory reset command, text size, firewall, crash watch, fwupd, screensaver, `koompi toggle`, `koompi osd`).
This plan is what is still missing against Omarchy 4.5, and what neither has.

## What has changed at Omarchy since August

Omarchy 4 replaced Waybar, Walker, Mako, SwayOSD, hyprlock, hypridle, impala, bluetui and wiremix with one Quickshell shell, the same architecture KOOMPI has had all along.
So the comparison is now shell against shell.
Omarchy 4.5 added a floating desktop with a dock, 10 workspaces per monitor, an Appearance menu, video wallpapers, a sub-minute installer (prebuilt root image), 50 UI languages with CJK input, native Apple Silicon, and their own apps (Omasnap, Omawrite, Hype, Signed, gliff).

## Where KOOMPI already leads (keep it that way)

- **AI on the desktop:** desktop and browser control with a stop chord, a local model (LiteRT-LM) as the default, long-term memory, local crash diagnosis. Omarchy launches third-party agent CLIs and shows their usage; it has no agent of its own.
- **Khmer:** Kiri dictation in Khmer, OCR in English and Khmer, the screen translator, us/kh layouts with fcitx5. (The UI itself is not in Khmer yet, see G2.)
- **Theming reaches GTK4/libadwaita** through matugen; that is Omarchy's open issue #7557.
- **Mac and Windows arrivals:** Quick Look, the global menu, a Mission Control overview, Launchpad, the Waffle (Windows) layout, a 15-step tour, an on-screen keyboard.
- **Crash recovery:** a Hyprland crash restarts the KOOMPI desktop (locked if it was locked), not a safe mode (`koompi-session`, committed 735e8a823, not yet deployed).
- **Signatures into Okular, per-desk wallpapers, a screen translator, Google Lens**: Omarchy has none of these.

## Gaps, in the order to build them

Size: S is a day or less, M a few days, L a week or more.

### First: promises the code does not keep

| # | Gap | KOOMPI today | Omarchy 4.5 | Size |
|---|---|---|---|---|
| G1 | **Snapshots and factory reset are unreachable** | `koompi snapshot` and `koompi-factory-reset` need the snapper `root` config and `@baseline`, which only `installer/src/post_install.sh` creates, and nothing runs that script. The ISO installs no snapper. ISO installs take the git update route, which never snapshots. `docs/manual/10-updates-and-going-back.md` claims snapshots work. | Snapper before every update, Limine boot menu of snapshots, `@factory` reset in Setup | M |
| G2 | **No Khmer UI** | 14 languages, no `km_KH`; already first in `TODO.md` (1521 keys) | 50 languages | L |
| G3 | **Displays: no resolution or scale choice** | Settings and `koompi display` set position and refresh rate only; scale is shown read-only. The 2026-11-19 HDMI monitor (native 1280x720, driven at 1920x1080) is the case this cannot fix from the UI. | `Super+/` steps scale; DDC brightness; clamshell and mirroring | M |
| G4 | **LocalSend is half-wired** | The firewall opens 53317 for it (`sdata/install/setups/system.sh:200`), but no package installs it and nothing offers it | LocalSend preinstalled, Share menu | S |
| G5 | **The packaged update route is theoretical** | The `[koompi]` repo is a skeleton; every machine updates from git; there are no channels | Own signed repo and mirror; stable/RC/edge/dev; kernel and firmware rows | L |

### Then: what Omarchy has and KOOMPI does not

| # | Gap | Size |
|---|---|---|
| G6 | **Printing.** No CUPS, no discovery, no Settings page. Ship CUPS with avahi/nss-mdns discovery on and a Printers page; Omarchy has CUPS but discovery is off, so this beats it. | M |
| G7 | **Named themes.** KOOMPI only derives colours from the wallpaper. Add curated presets (one colours file each, fed through matugen) and a theme picker with live previews, a wallpaper remembered per theme. | M |
| G8 | **The default terminal is not themed.** WezTerm keeps a fixed KoompiGreen scheme (`dots/.config/wezterm/wezterm.lua:34`); only kitty and ptys follow the wallpaper. | S |
| G9 | **Two wallpapers ship** (`wallpapers/`). Omarchy ships several per theme. A KOOMPI pack, Cambodian art included, offline. | S |
| G10 | **Per-desk layout.** Omarchy cycles dwindle, scrolling and floating per workspace (`Super+L`); KOOMPI's `koompi windows` toggles tiling and stacking for all desks at once. | M |
| G11 | **10 desks per monitor.** Omarchy 4.5 gives each monitor its own 1–10 and restores them on replug. KOOMPI now caps at 10 desks in total, shared by all monitors (done in this change). Per-monitor desks are the next step if two-screen users ask. | M |
| G12 | **Dev environments.** No mise, no language installers, no Docker databases, no Windows VM. Omarchy: `install-dev-env` for about 15 languages through mise, Docker DBs, a Windows VM in Docker. | M |
| G13 | **Capture.** No QR decode, no webcam overlay in recordings, and recording uses wf-recorder (CPU encode) rather than gpu-screen-recorder (hardware encode, which matters most on weak laptops). | S each |
| G14 | **Alt+Tab switcher.** Alt+Tab flips to the previous window only; `docs/navigation.md` lists the switcher as phase 2. | M |
| G15 | **Network.** 802.1X (enterprise/school Wi-Fi) is a TODO; no VPN import (WireGuard, OpenVPN). Omarchy has 802.1X, Wi-Fi QR sharing and captive-portal sign-in, but no VPN UI (their #8528), so VPN beats it. | M |
| G16 | **Hardware quirks table is empty.** The DMI layer exists with two quirks (fn keys, Wi-Fi power save); no KOOMPI model is listed. Omarchy has per-model fixes for about 30 machines. | S per model |
| G17 | **Install for another owner / unattended install.** KOOMPI sells laptops: an OEM mode (install at the factory, the owner sets up user and LUKS on first boot) and a `cidata`-style answers drive for labs. | M |
| G18 | **Universal clipboard keys.** Omarchy makes Super+C/V/X the same in terminals and apps. | S |
| G19 | **Bar widgets.** `koompi plugin` is a proof of concept with one slot (the clock). Omarchy: `bar put|move`, plugins from git, Tailscale and weather panels. | M |
| G20 | **Faster install.** Omarchy 4.5 unpacks a prebuilt root image (under a minute). KOOMPI's ISO runs archinstall, then the full `install.sh` from git on first boot, which needs a network. | L |

### Beyond Omarchy: what its users say is missing

| # | Gap | Why |
|---|---|---|
| B1 | **Untrusted-string review.** Omarchy's 2026 security post found command injection through video titles, notification bodies and USB device names. Add a test that fails when a shell script or dispatch string interpolates a window title, notification text, device name or file name without quoting. | Their biggest criticism; cheap for us to prevent |
| B2 | **Rollback that includes config.** Omarchy's snapshots do not cover `$HOME` or migration state. Snapshot `~/.config` (or the migration state) with the system, so going back really goes back. | Their #5105, #6866 |
| B3 | **Choose apps at install, and a minimal install.** Their #2506 and #1183. | Schools want lean images |
| B4 | **Fleet management for schools.** Neither has any MDM story: enrol a lab, push settings and apps, lock settings, reset between classes. | KOOMPI's market |
| B5 | **Secure Boot and TPM unlock.** Omarchy requires both off. sbctl signing and systemd-cryptenroll TPM2 unlock. | Install friction on new laptops |
| B6 | **Video stops the screensaver.** Omarchy's top open issue (#6475). Make sure a playing video (browser, mpv, fullscreen or not) holds off the screensaver, lock and DPMS here, with a test. | Unverified here; check before claiming |
| B7 | **Idle memory.** Omarchy idles at about 1.5 GB. Measure KOOMPI's and publish it; the 4 GB floor is a KOOMPI promise (`CONTEXT.md`). | A number to beat |
| B8 | **Kinetic touchpad scrolling** and **saved window layouts** (their #9341, #8535). KOOMPI has `SessionRestore`; finish it as named layouts. | Requested there, half-built here |

## Not taken

- **The floating desktop with a dock as a mode.** `TODO.md` states KOOMPI is a tiling desktop and drops floating habits that fight the tiles; the dock exists (off) and `koompi windows` already stacks. Revisit only by amending `docs/navigation.md`.
- **Blocking plain `pacman -Syu`.** The August audit kept the promise that none of KOOMPI is load-bearing for Arch users.
- **Their own app suite** (Omawrite, Omacalc, Hype, Signed). KOOMPI already signs PDFs in Okular; write apps only where a gap hurts.

## Docs that disagree with the code (fix with G1)

- `README.md` says the Zig installer TUI is "not wired in yet"; the ISO's `.automated_script.sh` runs it.
- `docs/agents/SKILL.md` says hooks are planned; `koompi-hook` exists with four events.
- `docs/navigation.md` "Phase 2" lists the overview and the notification center as unbuilt; both exist.
- `modules/waffle/README` says Super+Alt+W switches layouts; that chord is now random wallpaper (the switch is Ctrl+Super+P).
- `docs/manual/10-updates-and-going-back.md` promises snapshots (G1).

## Suggested first wave

G1 (snapshots that work), G3 (resolution and scale), G4 (LocalSend), G8 (theme WezTerm), G9 (wallpapers), G13 (QR, hardware recording), B6 (check video holds idle): each is S or M, each fixes something a user meets in the first week, and none needs a decision from Rithy.
G2 (Khmer UI) is the largest single gain and is already first in `TODO.md`.
