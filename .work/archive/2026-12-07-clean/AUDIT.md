# KOOMPI clean-up: the cut list (2026-12-07)

Approved 2026-12-07 by Rithy: **wave 1** (Part 1 and Part 2), as written here. Part 3 is open; nothing in it is touched until Rithy answers. The auditors' hand-backs, with every ID's evidence, are in `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/` (A, B, C, C-G, C-I, D, E) and `/home/userx/.tmp/AUDIT-handoff/B/fork-{pkgs,hypr}.md`; the lead's re-check is `/home/userx/.tmp/AUDIT-handoff/lead/verify.out`.

The founder asked: "audit what we don't use and remove what we don't need ... beautiful both inside and outside."

Five read-only auditors went through the tree at `00368690b` (dev plus release 4 plus the media-chip move):
- A: the shell's QML
- B: the system side (dots, setup, packages)
- C: the native code (shelld, audiod, globalmenu, installer)
- D: tests, docs, CI and the repository
- E: what users see, judged by the five design decisions

IDs below are the auditors' own (A1, B28, C14 ...).

**The lead's re-check.** I rechecked every file the auditors called dead or orphaned (185 rows) with my own script: `/home/userx/.tmp/AUDIT-handoff/lead/verify.py`, output in `verify.out`.
- 60 rows have no reference left anywhere.
- The other 125 are referenced only by what goes with them: docs, tests, PKGBUILD lines, `matugen/config.toml` entries, fallback binds, `Cargo.lock`.
- No live product code reaches any of them.
- I also spot-checked the strongest non-file claims, and they hold:
  - the 7 unread keys and states;
  - the font nothing installs;
  - rust being only in koompi-kiri;
  - the plasma prompt;
  - the hard-coded weather icon;
  - the untranslated string;
  - `topLeftIcon: "distro"`.

How the work would run: small jobs, each with tests, the full suite, a deploy to the founder's desktop while unlocked, and its TODO line moved to DONE.md.

---

## Part 1. Bugs the audit found (fixes; nothing to decide)

| # | What | Where | Size |
|---|---|---|---|
| 1 | Every fresh install draws the shell in a fallback face. The UI font, Google Sans Flex, is installed by nothing; this machine has 19 copies that no package owns. Package it like Space Grotesk, checking its licence first (B28). | `Config.qml:222`, `sdata/` | S |
| 2 | Nothing installs Rust. koompi-shelld and the global menu build only because Kiri's package pulls rust, so with `--no-apps` the Wi-Fi list and charge limit come up empty (B218). | koompi-basic | S |
| 3 | Every ISO install pulls about 600 MiB of Plasma: `-y` answers yes to plasma-browser-integration (B217). Make the default no. | `install-deps.sh:109` | S |
| 4 | Machines without a touchscreen get a failed unit at every login: touch-gestures exits 1 under `Restart=on-failure` (B32). | touch-gestures unit | S |
| 5 | The cargo builds run in the `( cd && run )` subshell that common.sh forbids, so a failed build shows a second, misleading error (B29). | `system.sh:20`, `globalmenu.sh:19` | S |
| 6 | The weather tile always shows a cloud. The icon is hard-coded, and 12 weather fields are fetched and never shown (A12). | `WeatherTile.qml:18`, `Weather.qml` | S |
| 7 | Two strings never translate: a stray space breaks the key match (A41). | `AiChat.qml:85`, `TrustLedger.qml:94`, `FeedbackService.qml:129` | S |
| 8 | Debug output: 56 live log lines. One logs a notification's command line on every action (A37). | `Notifications.qml:92` and others | S |
| 9 | shelld refetches everything on any Hyprland event it does not know. The swipe plugin's per-pixel event costs 8 queries plus a 48 KB file read each time (C14). | `hyprland/src/event.rs:122` | S |
| 10 | When a service goes down, its reason is recorded nowhere (C15). | shelld, `ShellServices.qml:143` | S |
| 11 | With no shelld binary, the shell forks every 3 s forever. Its in-tree path resolves to `/home/shell-services/...` (C16). | `ShellServices.qml:22,177` | S |
| 12 | The bar's one button shows the distribution's logo: the Arch logo on a plain Arch install. About and the tour both call it the KOOMPI logo (E23). | `Config.qml:336` | S |
| 13 | What teaches the desktop is wrong (E17-E19, D24-D27): | | S |
| | - six tour steps describe the old desktop; | `tour/steps.js` | |
| | - the welcome tip names a button that is gone; | | |
| | - the agents' koompi skill says hooks and plugins are unbuilt; | `docs/agents/SKILL.md` | |
| | - the README status table is wrong; | | |
| | - navigation.md's "Phase 2, not yet built" list holds built or cut things; | | |
| | - manual 05 says the update glyph shows a count. | | |
| 14 | CI's Tests workflow is almost certainly red on every push: a 16-name skip list against about 95 tests that skip on tools the image lacks (D23). | `.github/workflows/tests.yml` | M |
| 15 | The file-length ratchet never lowers an allowance after a file shrinks (D17). | `tests/test_file_length.sh` | S |

## Part 2. Dead, verified: approve as one batch

Nothing here is reachable by a user, except where noted. Size is total work per group.

**Native code (C), about 10,450 lines with the session crate, about 8,000 without:**
- `audiod/` and the `audio` crate, decided D1 on 2026-10-15. This ends the two failures in every full suite (C1).
- The `tray` and `notifications` crates, decided D3 on 2026-10-16 (C2).
- Dead public API in the live crates, two unused Cargo dependencies, daemon commands the shell never sends, and wire fields no QML reads (C4, C11-C13).
- The second copies of the battery thresholds, the poll factor and the brightness multiplier. The QML owns each of these (C8-C10).
- PROTOCOL.md and about 100 Rust comments that cite QML that is gone (C20-C22).
- Global menu leftovers (C-G3 to C-G9) and dead installer strings and states (C-I3, C-I4).

**Shell (A):**
- 16 QML files nothing reaches: 13 in `common/widgets/`, plus `ImageDownloaderProcess`, `AdaptedMaterialScheme` and `bar/Resources` with `bar/Resource` (A1-A4, A18).
- 20 Config keys nothing reads (A5-A9).
- 3 GlobalStates entries, about 75 properties and functions, and 27 Appearance tokens (A10, A11, A13).
- 7 assets (A17).
- 42 orphan translation rows, and the duplicate translation README (A16, A26).
- Commented-out code and TODO debris (A38, A49).
- `SearchBench.qml`, which is loaded at every start, together with D5's search bench: 1.3 MB in `tests/bench/search/` (A44, D5).
- `panelFamilies/`, which wraps a single family (A43).
- `ConflictKiller` and the WARP toggle, both for tools nothing installs (A36, A48). Both are likely dead.

**System (B):**
- Upstream and app leftovers: `dots-extra/`, `zshrc.d/`, `auto-Hypr.fish`, Kvantum (560 KB), the ags and Konsole matugen templates, foot, the thorium flags, `koompi/assets/*.png`, the noop migration, `install_cli_compat`, and `kde-material-you-colors` (B1-B9, B12, B13, B15).
- `diagnose`, which is end-4's script and offers to upload its results to 0x0.st; keep `koompi doctor`. With it go the `health` and `status` aliases (B14, B24, D8).
- end-4's docs: `deps-info.md`, the dist-arch README, `previous_dependencies.conf` and `outdate-detect-mode` (B205, B209, B210).
- PKGBUILDs nothing builds or installs: bibata, koompi-sd, koompi-desktop, koompi-desktop-experience and koompi-oem (B200, B202-B204). koompi-oem is the open TODO "Later" line.
- Unused package entries: go-yq, wget, ttf-rubik-vf, libportal-gtk4, runtime cmake, five Qt modules, and the gtk4 stack in koompi-python (B206-B208, B211).
- Hyprland config:
  - about 45 dead layer-rule lines;
  - rules for apps KOOMPI does not ship;
  - the `Super+Alt+K` bind to kiri-gui, which `koompi-kiri` does not build (correction: your machine has a hand-installed `~/.local/bin/kiri-gui` from Jul 30, so on yours the bind works; cutting it only changes new installs, where it does nothing today);
  - `GTK_MODULES` naming a module that is never installed;
  - the "Some fix idk" duplicate env import (B301, B302, B309, B311, B319, E48).
- `hyprland-portals.conf` and the kdeconnect D-Bus override. Both are likely dead and shadowed (B10, B11).

**Repository (D):**
- end-4's GitHub automation: auto-close-issue, the AI moderator on every issue, dump-github-context, and the svg (D1).
- `licenses/LGPL-3.0.txt`, likely unused (D3).
- `.work/tools/qt_menus.sh` (D4).
- Stale `.gitignore` lines (D22).
- Fold three weak static tests into the live tests that already cover them (D10, D11, D13).

**Kept, not cut:** `koompi-hw-match`. It is the hook the Omarchy plan's G16 (KOOMPI model quirks) needs.

## Part 3. Your calls, with my pick

| # | Question | My pick | Why |
|---|---|---|---|
| 1 | The vertical bar, the bottom bar, and the Float, Rect and autohide variants (774 lines plus about 70 branches in 27 files). | **Cut**: top bar, Hug style only. | No island, no window identity, no timer chip; every change is done twice. |
| 2 | `koompi windows` stacking (`Super+Shift+Space`). | **Cut** | A floating-desktop habit the TODO's opening line drops. |
| 3 | The scroll wheel on each half of the bar (brightness left, volume right), and the hot corner. | **Cut the wheels; keep the corner**, which you use. | The wheels are hidden doors; the keys and the panel do the same job. |
| 4 | The island's Ask and the assistant window: two AI surfaces. | **Keep both.** Ask is the quick question; "Open in window" hands off. | Different sizes of one job, with one door each. |
| 5 | The welcome window versus the tour. | **The tour is the first run.** The welcome window keeps only language and AI policy. | Four ways to learn the keys becomes one. |
| 6 | Duplicate chords: desks have 4 families, plus media, mute, focus, move and screenshot. | **One chord per action**, plus the XF86 keys. | Kept by `bde513138` for a reason that no longer holds. |
| 7 | Search's "/" commands (`/dark`, `/wallpaper`, `/todo` ...) and search's `translate`. | **Cut**: the command list and the Translate page do these. | One way. |
| 8 | The island's Ask/Translate buttons and the plain-Tab page jump. | **Cut** | The page row and Ctrl+5 do it. Plain Tab also blocks Tab from reaching the controls. |
| 9 | Night light in 4 places with two names and two ranges; keep awake, power profile and charge limit each in 2. | **One home each**: night light in its tile and Settings › Displays; keep awake and power on the panel; charge limit in Settings. | One way. |
| 10 | About 45 Settings rows have one right value. | **Make them defaults**, mostly at your values. About 10 replace a value you chose: unread count, tray pinning, click-for-tooltips, Han numerals, seconds, Levenshtein search, update interval, developer commands, transparency, round corners. | Defaults over options. |
| 11 | The periodic table in the shortcut sheet; Work safety, with its adult-keyword lists; test binds shipped to users (one shows a random `~/Pictures` image as "Discord (fake)"). | **Cut** | Upstream jokes. |
| 12 | "Google Lens" (`Super+Shift+A`) uploads your screenshot to the public host uguu.se. | **Cut**, or ask before every upload. | Privacy. |
| 13 | kitty, fish, starship and foot beside WezTerm and zsh; about 8 ways to open a terminal; updates run as `kitty … pkexec pacman -Syu`, bypassing `koompi update`. | **One terminal (WezTerm), the login shell, one helper.** | One way, and updates go through `koompi update`. |
| 14 | The fallback binds when the shell is down (fuzzel, wlogout and others; about 10). | **Keep two** (launcher, power menu); cut the rest. | Recovery matters; ten doors do not. |
| 15 | The half-built packaged install route: branding, Plymouth, the GRUB theme and the swipe plugin reach no shipped machine (B213-B216). | **The git route is the one route.** Move branding into setup so ISO installs get the boot and login look; cut the dormant metas and the repo skeleton. | One route, and it should look finished. |
| 16 | The KDE edition PKGBUILDs (CONTEXT.md still says "KDE editions"). | **Cut** | The desktop is Hyprland. |
| 17 | The `session` crate (D3: "keep until N6", which has not started). | **Delete**; git keeps it at `f7f8290df`. | Nothing uses it. |
| 18 | `docs/brainstorm/` (93 files, your early OS vision) and the parked SD design set. | **Move them to the vault** or their own repo. | Not this repo's work. |
| 19 | `.work/` is tracked though gitignored (269 files). AGENTS.md is gitignored, so it is unbacked. | **Untrack `.work`** (tools move to `tools/`, one vault page per campaign). **Track AGENTS.md.** | History in one place; the rules backed up. |
| 20 | `FUNDING.yml` puts an end-4 Sponsor button on KOOMPI's repo; the issue templates send people to end-4's tracker. | **Replace both with KOOMPI's own; thank end-4 in UPSTREAM.md and About.** | Credit stays; doors point home. |
| 21 | 13 languages are about 75% English; there is no Khmer. | **Keep them**: the English fallback costs nothing. **Cut the "Generate with Gemini" button.** Khmer comes with the Khmer campaign. | A translator's tool is not a setting. |
| 22 | Khmer numerals for the desks (today there are Han and Roman maps). | **Add Khmer, cut Han.** | KOOMPI's users. |

## Part 4. Beautiful inside (after the cuts)

| What | Why | Size |
|---|---|---|
| One colour module: an exact `ColorUtils.mix`, one luminance, one contrast (A19, A20). | Four private copies and two cutoffs today. | M |
| One wire with one owner per fact. shelld owns the active player (it fixes the TODO's lyrics bug and retires the 3 s playerctl poll), keyboard and keybinds, and Hyprland reads. The QML owns thresholds and factors (C5-C10). | Two copies already disagree. | M |
| One Rust workspace and one daemon: fold the global menu into shelld (C-G1, decided D2 and N2). | Two zbus stacks, three Hyprland clients. | L |
| One process and reload library for setup, update and `koompi-reload` (B22, B23). | Four reload paths. | M |
| One owner table for every file in `dots/` (B, Beautiful inside #2). | Setup and `koompi-migrate` disagree today (B304). | M |
| One headless test harness (D15, D18). | 88 hand-rolled KWin launches; it would empty `system-bus-allow.txt`. | L, one test at a time |
| CI generated from the suite (D23). | Stays honest by construction. | M |
| One key catalogue and renderer (E40); one `keybinds.lua` (E39); one first run (E6, E7). | | M |
| Names that say what things are: `sidebarRight/` plus `controlCenter/` become `rightPanel/`; `TaskbarApps`; `ILLOGICAL_IMPULSE_VIRTUAL_ENV`; `hugeass`. | Upstream names for KOOMPI things. | L |
| SearXNG as a user unit, not Docker (B51). | Docker and wait-online leave the boot path: about 150 MB and 4.3 s. | M |

## Order of work

1. **Wave 1, no decisions needed:** Part 1 and Part 2, in four parallel jobs (native, shell, system, docs/CI/repo). Each job deletes or fixes, then runs its tests. The lead runs the full suite, deploys while unlocked, and updates TODO and DONE.
2. **Wave 2, after your answers to Part 3:** the user-facing cuts, the Settings defaults, and the modes.
3. **Wave 3:** Part 4, largest value first: the one wire, one colour module, one reload library, then the test harness.
