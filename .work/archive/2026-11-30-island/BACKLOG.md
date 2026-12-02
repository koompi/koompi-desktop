# Campaign: the island, from docs/design/island-2026-11.md

Goal: build KOOMPI's own version of Nusa's "living notch", an island that rests in the bar's centre and opens beneath it, and remove the surfaces it replaces (media controls popup, on-screen display, the right panel's cards and drawer pages, the bar's pomodoro popup, the left sidebar's translator tab).

Started 2026-11-30 on `dev` at `6e2a427cd`.
Lead: the Opus main session. It dispatches, verifies, merges, pushes and deploys.
Workers: Opus, one job each, each in its own git worktree cut from `dev`.
Planner: wrote the design doc, this file, `jobs/CONTRACT.md` and `jobs/N01` to `N08`. No code.
The previous campaign is in `archive/2026-10-07-ux-10x/`.

Rules for every worker: `jobs/CONTRACT.md`. Tools: `tools/heavy.sh`, `tools/shellshot.sh`, `tools/hyprshot.sh`.

## Baseline

- Command: `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on `6e2a427cd`, in a clean detached worktree (lead, 2026-11-30).
- Result: **229 passed, 2 skipped, 3 failed.**
  - skipped: `test_hypridle_logged.sh`, `test_search_bench_parity.sh`.
  - failed: `test_audiod_no_socket.sh` and `test_shell_services.sh` (both: "audiod does not build", `build.zig:11` `.ReleaseSafe` is gone in zig 0.17.1; audiod is slated for deletion, D1); `test_overview_tiling.sh` (known flake: "dragging alpha's tile onto the new-desk slot left it on desk '1'").
  - So `test_shell_services.sh` fails on `dev` before any job. A Rust job reports its result and shows the failure is still only the audiod build.
- Base for wave 1: `dev` after the lead's setup commits (the dispatch prompt names the exact commit). `shell-services/Cargo.toml` now has `koompi-mpris = { path = "mpris" }`; `Cargo.lock` did not change.
- The founder's uncommitted desk-walk work is in `git stash` (`stash@{0}`, "desk-walk WIP from 2026-11-19"), not in the tree. The lead pops it after the campaign.
- Known before the run (from `~/.config/koompi/TODO.md`): under Hyprland 0.57 the nested compositor ignores the tests' monitor mode, so `test_window_gaps`, `test_screen_corners` and `test_scratchpads` fail; `test_overview_tiling` and `test_search_quicklook` are flaky; `test_session_menu`, `test_bar_menu_glass` and `test_launch_identity` depend on the environment; `test_translation_keys` fails on strings added earlier. A worker's new `Translation.tr` strings will add to that last one: name them in the report, do not edit the JSON.
- `heavy.sh cargo test --workspace` in `shell-services` on `6e2a427cd`: exit 0, every test result ok (largest suites 55, 31, 26, 25 passed; 18 ignored in total). No failures.

## Before dispatch (lead)

1. Done (stashed). Commit or stash the uncommitted desk-walk work in the main checkout. It touches `docs/navigation.md` (Workspaces section), which N01, N04, N06 and N07 also edit, and `hypr/hyprland/variables.lua`, `lib/init.lua`, `bar/Workspaces.qml`, `bar/WindowActionsMenu.qml`, `settings/BarConfig.qml`, `waffle/taskView/TaskViewContent.qml`, `docs/manual/03-desks.md`, `tests/test_desk_walk_bounded.sh`, which no job owns.
2. Done. Before N02: in `shell-services/Cargo.toml` add `koompi-mpris = { path = "mpris" }` under `[workspace.dependencies]`, and refresh `Cargo.lock`.
3. Before N05: add `"lyrics"` to `members` and `koompi-lyrics = { path = "lyrics" }` under `[workspace.dependencies]`; the crate directory itself is N05's. No external crate is needed by either job.
4. Tell each worker its base commit in the dispatch prompt.

## Jobs

| Job | Title | Kind | Owns | Depends on | Wave |
| --- | --- | --- | --- | --- | --- |
| N01 | The island shell: window, position, states, keys, IPC, chips, page registry | QML | new `modules/koompi/island/**`; new `modules/common/IslandOptions.qml`; `modules/common/Config.qml` (one line in, one out); `GlobalStates.qml`; `panelFamilies/KoompiFamily.qml`; `modules/koompi/bar/BarContent.qml`, `bar/Media.qml` (click target only); `verticalBar/VerticalMedia.qml` (click target only); `modules/waffle/actionCenter/WaffleActionCenter.qml` (one shortcut alias); new `modules/settings/interface/IslandSection.qml` + its `qmldir` and `InterfaceConfig.qml` row; `hypr/hyprland/keybinds.lua` line 72; `hypr/hyprland/rules.lua` (island layer rules); `docs/navigation.md` (new Island rows and paragraphs, the bar-order paragraph); `docs/manual/05-the-strip-along-the-top.md` (where the media and timer chips sit); `tests/test_lazy_surfaces.sh`; new `tests/test_island_shell.sh` | none | 1 |
| N02 | `mpris` served by koompi-shelld | Rust | `shell-services/shelld/**`, `shell-services/mpris/**`, `shell-services/shelld/PROTOCOL.md` | lead step 2 | 1 |
| N03 | The peek replaces the on-screen display | QML | `modules/koompi/island/peek/**`; delete `modules/koompi/onScreenDisplay/**`; `panelFamilies/KoompiFamily.qml`; `dots/.local/bin/koompi-osd` (header comment); `modules/settings/interface/OsdSection.qml` (wording only); `tests/test_osd_cli.sh`; new `tests/test_island_peek.sh` | N01 | 2 |
| N04 | Day and Timer pages; the right panel gives up its cards and drawer pages | QML | new `island/pages/day/**`, `island/pages/timer/**`; `modules/koompi/sidebarRight/{SidebarRight,SidebarRightContent}.qml`, `sidebarRight/glance/**`, `calendar/**`, `todo/**`, `pomodoro/**`; `bar/Pomodoro.qml`, `bar/PomodoroPopup.qml`, `bar/Bar.qml` (popup list); `hypr/hyprland/keybinds.lua` lines 63-66; `hypr/hyprland/keybinds_shell_extra.lua`; `modules/koompi/tour/steps.js` (right-panel step); `docs/navigation.md` (right panel, bar popups, keyboard map rows); `docs/manual/05-the-strip-along-the-top.md`; `tests/test_sidebar_drawer_binds.sh`, `test_notification_center.sh`, `test_bar_keys.sh`; new `tests/test_island_day.sh` | N01 | 2 |
| N05 | `lyrics` served by koompi-shelld | Rust | new `shell-services/lyrics/**`; `shell-services/shelld/**`; `shell-services/shelld/PROTOCOL.md` | N02, lead step 3 | 2 |
| N06 | Now Playing page; media controls removed | QML | `island/pages/media/**`; delete `modules/koompi/mediaControls/**`; `bar/Media.qml`; `verticalBar/VerticalMedia.qml`; `controlCenter/{CcNowPlayingPage,CcMainPage}.qml`; `sidebarRight/{SidebarRight,SidebarRightContent}.qml` (Now Playing page only); `panelFamilies/KoompiFamily.qml`; `GlobalStates.qml`; `services/Cava.qml`; `services/ShellServices.qml`; new `services/MediaClock.qml`; `modules/common/Appearance.qml` (two sizes out); `hypr/hyprland/rules.lua` (media rule); `docs/navigation.md` (media rows); `docs/manual/05-the-strip-along-the-top.md`; `tests/test_media_empty_state.sh`, `test_cava_gating.sh`, `test_lazy_surfaces.sh`, `test_launch_paths.sh`, `test_control_center.sh`; new `tests/test_island_media.sh` | N01, N02, after N04 | 3 |
| N07 | Ask and Translate pages; the sidebar's translator tab removed | QML | new `island/pages/ask/**`; delete `sidebarLeft/Translator.qml`, `sidebarLeft/translator/**`; `sidebarLeft/SidebarLeftContent.qml`; `bar/LeftSidebarButton.qml`; `modules/settings/interface/SidebarsSection.qml`; `modules/common/Config.qml` (`sidebar.translator` out); new `hypr/hyprland/keybinds_island.lua` + its `require` in `hypr/hyprland.lua`; `modules/koompi/tour/steps.js` (left-panel step); `docs/navigation.md` (left sidebar rows); `docs/manual/09-the-assistant.md`; new `tests/test_island_ask.sh` | N01 | 3 |
| N08 | Lyrics column and its consent | QML | new `island/pages/media/Lyrics*.qml`; `island/pages/media/MediaPage.qml`; new `services/Lyrics.qml`; `services/ShellServices.qml`; `modules/settings/PrivacyConfig.qml`; `docs/design/island-2026-11.md` (status line); new `tests/test_island_lyrics.sh` | N05, N06 | 4 |

All paths under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `shell-services/`, `tests/`, `docs/` or `dots/.local/`.

Waves: 1 = N01 + N02. 2 = N03 + N04 + N05. 3 = N06 + N07. 4 = N08.
Changed 2026-11-30 by the lead: N07 moved into wave 2 (it needs only N01). It shares `tour/steps.js` and `docs/navigation.md` with N04, by section. Wave 3 is N06 alone.
Inside a wave the file sets are disjoint, with one exception that is by section, not by file: `docs/navigation.md` in wave 3 (N06 the media rows, N07 the left sidebar rows).
`KoompiFamily.qml`, `GlobalStates.qml`, `Config.qml`, `rules.lua`, `keybinds.lua`, `tour/steps.js`, `ShellServices.qml` and the two `SidebarRight*.qml` files are each owned by one job per wave.
N02 and N05 both own `shell-services/shelld/**`, in different waves.

Translation JSON files belong to nobody.
Files with someone's uncommitted work that no job owns: see "Before dispatch", step 1.
The `waffle` family is untouched except N01's one alias, which keeps `Super+M` doing something there.

## Verify (lead, per job)

Re-run the job's own tests and its acceptance list, then the suite, and read the job's screenshots.
A worker's "done" is a claim.

## Deploy (lead only, on the founder's word)

The live host is a separate step from the repository, and a repository pass is not proof the live desktop works.

1. Never while the session is locked: `./setup update` restarts the shell, and that kills the lock screen. Check `loginctl show-session "$XDG_SESSION_ID" -p LockedHint` says `no`. (`reload_session` in `sdata/lib/common.sh` defers the restart when locked, but do not lean on it.)
2. `./setup update` pulls the checkout's tracked branch before it copies. Know what it will pull.
3. After a Rust job (N02, N05) is merged: `./setup update --only-setups -y`, which rebuilds `koompi-shelld` into `~/.local/bin`.
4. `./setup update --only-files -y`: copies the config trees, reloads Hyprland, stops `qs` and the global menu daemon and starts `qs -c koompi` again. The shell is gone for a second or two; open windows are not touched.
5. Check on the live desktop: `qs -c koompi ipc call island toggle`; `Super+M`; a volume key (the peek); `Super+N` (no cards, no drawer pages); no `TypeError` or `ReferenceError` in the shell's log.
6. Best deployed after wave 3. Between waves 1 and 3 `dev` has the island with the old player card inside it and the old media popup unreachable by key; that state is fine for the repository and poor for a daily desktop.

## Close

When the campaign ends: update `docs/navigation.md` wherever a "not yet built" remains, delete closed lines from `~/.config/koompi/TODO.md`, move this directory's campaign files to `archive/2026-11-30-island/`, and send what is durable to the vault.

## Result (lead, 2026-12-02)

All eight jobs landed on `dev`, each re-verified by the lead before it was cherry-picked. N08 last: its four commits, then the lead's docs, translation keys (and the 33 keys only the removed surfaces used, deleted), the lyrics test reading lrclib in the translations as strings, and N08's `ShellServices.qml` fix (`bdf757af6`; on Qt 6.12 a `var` property assigned to itself does not notify other objects, so `wanted` and `outages` are replaced, never mutated). The worker was refused applying that fix; the founder said to continue and the lead applied it.

- Suite on `bdf757af6`: 235 passed, 2 skipped, 2 failed, both the baseline's "audiod does not build". `cargo test --workspace`: 347 passed.
- Pushed: `dev` at `a6c90d8dd`, PR #17 dev to main, not merged.
- Deployed to the founder's desktop 2026-12-02 22:43: `koompi-shelld` built as `setup_shell_services` does and installed to `~/.local/bin`, then `./setup update --only-files -y` with the 2026-10-23 defaults baseline (island added, `sidebar.translator` removed). Checked live: no Hyprland config errors, no TypeError or ReferenceError in the shell log, the island opens on Day, Now Playing shows Nothing playing, a `koompi-osd` peek shows under the bar, Super+M, Super+O and Super+Shift+C/D/T are bound. Not run: `--only-setups` (needs sudo; the island does not need it).
- Open items went to `~/.config/koompi/TODO.md`; platform traps to the vault's `koompi_de_gotchas`.
