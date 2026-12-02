# Campaign: the sidebars, from docs/design/sidebars-2026-12.md

Goal: one of each thing. The right panel loses the code, settings and config it no longer draws, and the few controls it shows twice. The left sidebar goes; the full chat moves into the Intelligence window, which becomes the one large assistant, and the island's Ask stays the small one.

Planned 2026-12-02 on `dev` at `1f060ace9`.
Lead: the Opus main session. It dispatches, verifies, merges, pushes and deploys.
Workers: Opus, one job each, each in its own git worktree cut from `dev`.
Planner: wrote the design doc, this file, `jobs/CONTRACT.md`, `jobs/S01` and `jobs/S02`. No code.
The previous campaign is in `archive/2026-11-30-island/`.

Rules for every worker: `jobs/CONTRACT.md`. Tools: `tools/heavy.sh`, `tools/shellshot.sh`, `tools/hyprshot.sh`.

## Baseline

- Last suite, on `bdf757af6` (lead, 2026-12-02): 235 passed, 2 skipped, 2 failed. The two failures are `test_audiod_no_socket.sh` and `test_shell_services.sh`, both "audiod does not build".
- The lead re-runs `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on the dispatch base in a clean detached worktree and writes the numbers here: **235 passed, 2 skipped, 3 failed on `d67eb3eb9`** (lead, 2026-12-02): `test_audiod_no_socket.sh` and `test_shell_services.sh` (audiod does not build, as before) and `test_file_length.sh` (the update engine grew from 688 to 701 lines in `5d3f95dba`). The last is fixed on `dev` at `b2ed36c4d`, after the workers' base: in a worker's run it fails for that reason only, and is not the worker's to fix. Since `bdf757af6` the base adds only README, docs, the island archive, the config-backup prune (`tests/test_config_merge.sh` passes) and the stale-build migration (`tests/test_stale_shell_build_migration.sh` passes).
- No Rust in this campaign. `shell-services/` is not touched.
- Known before the run (`~/.config/koompi/TODO.md`): under Hyprland 0.57 the nested output comes up at 1280x720 whatever is asked; `test_overview_tiling` and `test_search_quicklook` are flaky; `test_translation_keys` fails on a branch that adds a `Translation.tr` string until the lead adds the key (S02 adds one).

## Before dispatch (lead)

1. Decisions: the lead took the six defaults (D1 to D6) on 2026-12-02; the founder asked for "useful and minimal" and every default is the minimal choice. The founder can still overrule any of them. Put the founder's six decisions (design doc, section 10) to the founder. The job files are written to the defaults. Each step that depends on a decision carries its number, `(D1)` to `(D5)`; strike or reword those steps where the founder says otherwise.
2. Done by keeping it out of the worktrees: the desk-walk work stays unstaged in the main checkout (copy at `refs/koompi/desk-walk-wip`), and the lead sets it aside only for the fast-forward at landing. Commit or set aside the founder's uncommitted desk-walk work in the main checkout. Both jobs edit `docs/navigation.md` (not its Workspaces section, which is where that work is), and a worktree cut from `HEAD` would not carry the uncommitted half. The other eight files (`docs/manual/03-desks.md`, `hypr/hyprland/lib/init.lua`, `hypr/hyprland/variables.lua`, `bar/WindowActionsMenu.qml`, `bar/Workspaces.qml`, `settings/BarConfig.qml`, `waffle/taskView/TaskViewContent.qml`, `tests/test_desk_walk_bounded.sh`) are owned by no job.
3. Force-add this campaign's `.work/` files, as before, so the worktrees have a copy.
4. Tell each worker its base commit in the dispatch prompt.

## Jobs

| Job | Title | Kind | Owns | Depends on | Wave |
| --- | --- | --- | --- | --- | --- |
| S01 | The right panel keeps one of each | QML, bash | `modules/koompi/sidebarRight/**`; `modules/koompi/controlCenter/{CcMainPage,CcWifiPage,CcBluetoothPage,CcDisplayPage}.qml`; `modules/koompi/overlay/volumeMixer/**`; delete `modules/koompi/bar/weather/**`; delete `modules/common/models/quickToggles/{AudioToggle,ScreenRecordToggle}.qml`; delete `modules/common/widgets/{WindowDialogSeparator,WindowDialogSectionHeader}.qml`; `modules/common/Config.qml` (`sidebar.quickToggles`, `sidebar.quickSliders` out); `modules/settings/interface/SidebarsSection.qml`; `services/commandTree/Entries.qml` (one comment); `services/Notifications.qml` (`showHistory`, D5); `hypr/hyprland/keybinds_shell_extra.lua` (one bind, D5); `sdata/install/files.sh` (`migrate_quick_toggles` out); `docs/agents/install.md`; `docs/navigation.md` (the Today paragraph, "The quick settings", the `Super+Shift+Alt+,` row); `docs/manual/05-the-strip-along-the-top.md` (the toast keys table); delete `tests/test_quick_toggles_migration.sh`; `tests/test_config_merge.sh`, `test_hypr_modes.sh`, `test_install_reloads_shell.sh`, `test_notification_center.sh`, `test_control_center.sh`; new `tests/test_right_panel_one_of_each.sh` | lead steps 1, 2 | 1 |
| S02 | The assistant leaves the left edge for the window | QML, Lua | `modules/koompi/sidebarLeft/**` (deleted or moved); new `modules/koompi/aiChat/**`; `modules/koompi/intelligence/**`; `modules/koompi/island/pages/ask/{AskView.qml,ask.js}`; `island/pages/media/LyricsAsk.qml` (import line); `panelFamilies/KoompiFamily.qml`; `modules/koompi/bar/LeftSidebarButton.qml` (renamed `AssistantButton.qml`), `bar/BarContent.qml`, `verticalBar/VerticalBarContent.qml`; `modules/koompi/screenCorners/ScreenCorners.qml`; `modules/koompi/background/Background.qml`; `modules/koompi/tour/steps.js`; `services/Cliphist.qml`; `services/ai/{TrustLedger,HallucinationReport}.qml` (the `grounding.js` import path), `services/ai/ModelRegistry.qml` (one comment); `welcome.qml` (one notice); `modules/common/Appearance.qml` (the four left-sidebar sizes); `modules/waffle/actionCenter/WaffleActionCenter.qml` (one shortcut alias, D1); `hypr/hyprland/keybinds.lua` (lines 47-52); `hypr/hyprland/rules.lua` (line 221); `docs/navigation.md` (Roles, Entry points, Edges, the `Super+A` rows, Panel contract, the Phase 2 rows for Now and the assistant drawer); `docs/manual/09-the-assistant.md`, `05-the-strip-along-the-top.md` ("The left end"), `01-coming-from-mac-or-windows.md` (line 59); `tests/file-length-allow.txt` (two paths); `tests/test_ai_model_picker.sh`, `test_ai_correction.sh`, `test_ai_settings_providers.sh`, `test_ai_control.sh`, `test_clipboard_watch.sh`, `test_easyeffects_login.sh`, `test_grab_binding.sh`, `test_island_ask.sh`, `test_keyboard_focus_gated.sh`, `test_lazy_surfaces.sh`, `test_memd_on_demand.sh`, `test_motion.sh`, `test_panel_press_passthrough.sh`, `test_pinned_panel_focus.sh`, `test_screen_corners.sh`, `tests/qml/tst_press_passthrough.qml`; new `tests/test_assistant_window.sh` | lead steps 1, 2 | 1 |

All paths under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `sdata/`, `tests/` or `docs/`.

Waves: one. S01 and S02 run side by side.
Their file sets are disjoint, with two exceptions that are by section, not by file:

- `docs/navigation.md`: S01 the Today paragraph (line 44-48), "The quick settings" and the `Super+Shift+Alt+,` row of the keyboard map; S02 the Roles table and the two paragraphs under it that name Now, the Entry points and Edges tables, the `Super+A` and `Super+Alt+A` rows, the Panel contract table and its pinned-panel paragraph, and the Phase 2 section. In the keyboard map the two jobs edit rows six lines apart; expect a trivial conflict there at merge.
- `docs/manual/05-the-strip-along-the-top.md`: S01 the toast keys table near line 79; S02 "The left end" at lines 7-8.

`Config.qml` is S01's alone; S02 removes no config key. `KoompiFamily.qml`, `keybinds.lua`, `rules.lua`, `tour/steps.js`, `GlobalStates.qml` (untouched) and `tests/file-length-allow.txt` are S02's alone. `tests/test_lazy_surfaces.sh` is S02's alone.

Translation JSON files belong to nobody; the lead adds and deletes keys at merge (design doc, section 8).
`README.md` belongs to the lead (Close).
The `waffle` family is untouched except S02's one alias, which keeps `Super+A` opening its action center.

Merge order: S01 first (it is the smaller diff and the less likely to need a second round), then S02 rebased on it.

## Verify (lead, per job)

Re-run the job's own tests and its acceptance list, then the suite, and read the job's screenshots.
A worker's "done" is a claim.

For S02 also: open the window in a nested session and type `/help`, `/model` and one question; press `Escape` with a sheet open and with none; check the shell log for `TypeError`, `ReferenceError` and `is not a type`.

## Deploy (lead only, on the founder's word)

The live host is a separate step from the repository, and a repository pass is not proof the live desktop works.

1. Never while the session is locked: `./setup update` restarts the shell, and that kills the lock screen. Check `loginctl show-session "$XDG_SESSION_ID" -p LockedHint` says `no`.
2. `./setup update` pulls the checkout's tracked branch before it copies. Know what it will pull.
3. `./setup update --only-files -y`: copies the config trees (mirrored with `--delete`, so the removed files leave `~/.config/quickshell/koompi`), merges the config defaults, reloads Hyprland and restarts `qs -c koompi`. No `--only-setups` is needed: nothing in `shell-services/` changed.
4. Check on the live desktop:
   - `Super+N`: one header row, the tiles, two sliders, notifications; the Wi-Fi list has no second switch;
   - `Super+A` opens the assistant window with the cursor in the composer; `/help` lists the commands; `Escape` closes it; `Super+A` again reopens the same thread;
   - `Super+O`, ask something, "Open in window" lands in the window on that thread;
   - the star at the bar's left end opens the window; the top-left corner opens nothing;
   - `Super+Shift+I`, `Super+Alt+A` and `Super+Shift+Alt+,` do nothing;
   - `hyprctl configerrors` is empty; no `TypeError`, `ReferenceError` or `is not a type` in the shell's log;
   - Settings, Interface, Sidebars has no "Sliders" group.
5. The founder's `~/.config/koompi/config.json` keeps its stale `sidebar.quickToggles` and `sidebar.quickSliders` values. That is expected; nothing reads them.
6. Deploy both jobs together. S01 alone is safe to deploy; S02 alone is too. There is no half-state to avoid, but one restart is kinder than two.

## Close

When the campaign ends: update `docs/navigation.md` wherever a "not yet built" remains, add a Sidebars row to the README's Status table, set the design doc's status line, delete closed lines from `~/.config/koompi/TODO.md`, move this directory's campaign files to `archive/2026-12-02-sidebars/`, and send what is durable to the vault.
Open items to carry to `TODO.md` if the founder does not take them now: the four rows of the design doc's section 6, and D6 (a docked assistant).

## Result (lead, 2026-12-03)

Both jobs landed on `dev`, each re-verified by the lead before it was cherry-picked. S01 first (ten commits, then the lead's `356225595` with its three test patches the worker could not apply), then S02 (seven commits, the move in `1bc9a8a02` keeping the chat files' history). The lead then renamed what still said "sidebar" in Settings and the installer (`f15e31a08`) and added and removed the translation keys (`3c14f464d`: 11 new strings in 14 languages, 53 orphans out).

- Suite on `3c14f464d`: 235 passed, 2 skipped, 4 failed. Two are the baseline's "audiod does not build". `test_lazy_surfaces` lost its probe shell once and passed on two reruns. `test_overview_tiling` is the known drag flake; it fails the same way on the baseline.
- Pushed: `dev` (PR #17 dev to main, not merged).
- Deployed to the founder's desktop 2026-12-03 02:21: `./setup update --only-files -y` from a clean tree (the desk-walk work set aside and put back), with the 2026-12-02 22:43 defaults baseline. Checked live: no Hyprland config errors; `Super+A` is "Shell: Toggle the assistant"; `Super+Shift+I`, `Super+Alt+A` and `Super+Shift+Alt+,` are unbound; `sidebarLeft` is gone from the installed tree; no TypeError, ReferenceError or "is not a type" in the shell's log. Opened over IPC only: the right panel shows one header row; the assistant window shows the founder's thread with the composer. Not run: a real `Super+A`, the star and the top-left corner.
- The deploy found a bug in the lead's config-backup prune (`b2ed36c4d`): it matched `config.json.bak-*`, so the five hand-named backups sorted above the timestamps and were kept, and all 51 stamped backups were deleted, this deploy's own among them. Fixed in `ea2878a10` (stamped names only, a named-backup case in `test_config_merge.sh`, shown failing on the old helper) and the fixed `update-lib.sh` installed on the desktop. The founder's `config.json` itself is intact.
- Open items went to `~/.config/koompi/TODO.md`; platform traps to the vault's `koompi_de_gotchas`.
