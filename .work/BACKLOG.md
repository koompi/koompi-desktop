# Campaign: bar surfaces, from docs/design/bar-surfaces-2026-12.md

Goal: what touches the bar is cut from the bar, and fades with it. The island and Kiri's dictation pill take the bar's surface and colours; the assistant gets Automatic (the founder's ChatGPT plan when online, this computer otherwise); three things the live screenshots showed are fixed (tray icons, the assistant window's plumbing, a low-battery notice that stays).

Planned 2026-12-03 on `dev` at `a47974515`.
Lead: the Opus main session. It dispatches, verifies, merges, pushes and deploys.
Workers: Opus, one job each, each in its own git worktree cut from `dev` (job C: a worktree of `~/workspace/kiri`).
Planner: wrote the design doc, this file, `jobs/CONTRACT.md` and the eight job files. No code.
The previous campaign is in `archive/2026-12-02-sidebars/`.

Rules for every worker: `jobs/CONTRACT.md`. Tools: `tools/heavy.sh`, `tools/shellshot.sh`, `tools/hyprshot.sh`.

## Baseline

- Last suite, on `3c14f464d` (lead, 2026-12-03): 235 passed, 2 skipped, 4 failed: `test_audiod_no_socket.sh` and `test_shell_services.sh` (audiod does not build), `test_lazy_surfaces` (lost its probe shell once, passed on two reruns), `test_overview_tiling` (the known drag flake).
- The lead re-runs `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on the dispatch base in a clean detached worktree and writes the numbers here: **237 passed, 2 skipped, 2 failed on `a47974515`** (lead, 2026-12-03; the dispatch base `2ee4d025e` adds only the plan): `test_audiod_no_socket.sh` and `test_shell_services.sh`, both "audiod does not build". Skipped: `test_hypridle_logged.sh` (needs `KOOMPI_TEST_LIVE_LOCK=1`), `test_search_bench_parity.sh` (needs a bench-enabled qs). `test_lazy_surfaces` and `test_overview_tiling` passed this time; both are known to flake. Log: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/baseline-a4797.log`.
- Kiri (job C only): the lead records `cargo test` and `cargo clippy` on Kiri's base commit here when C is unblocked: **_**.
- Known before the run (`~/.config/koompi/TODO.md`): under Hyprland 0.57 the nested output comes up at 1280x720 whatever is asked; `test_overview_tiling` and `test_search_quicklook` are flaky; `test_translation_keys` fails on a branch that adds a `Translation.tr` string until the lead adds the key (A adds none; B, D, E, F, G may).

## Before dispatch (lead)

1. Decisions taken as the planner's defaults on 2026-12-03 (the founder said "go ahead and build" and can overrule any): Automatic covers Ask and the window; no ChatGPT model is hard-coded; Kiri solid first, glass second.
   Changed by the founder the same day, after wave 1 was built: the island gets a tab (B, step 9); the right panel follows the bar (H, rewritten, wave 3 after B); the tray goes into one button (new job I, wave 2).
2. The founder's uncommitted work stays in the main checkout, in nine files no job owns: `docs/manual/03-desks.md`, `docs/navigation.md`, `dots/.config/hypr/hyprland/lib/init.lua`, `dots/.config/hypr/hyprland/variables.lua`, `modules/koompi/bar/WindowActionsMenu.qml`, `modules/koompi/bar/Workspaces.qml`, `modules/settings/BarConfig.qml`, `modules/waffle/taskView/TaskViewContent.qml`, `tests/test_desk_walk_bounded.sh`. Worktrees are cut from `HEAD` and do not carry it. Note for A: `Workspaces.qml` and `WindowActionsMenu.qml` read `barScheme`; A may not edit them, and its report says whether either needs a change the lead must make after the founder commits.
3. Done by the workers instead: the lead did not measure how close together `hyprshot.sh` can take two `shot:` steps (the heavy lock was held by the baseline suite). Each worker measures it in its first frame sequence and reports the real spacing; if it is longer than 200 ms, the frame sequence shows the ends of a fade and the sampled test carries the timing (design doc, section 8).
4. Force-add this campaign's `.work/` files so the worktrees have a copy.
5. Tell each worker its base commit in the dispatch prompt. B's base must contain A; E's must contain D; F's must contain E.
6. Job C: do not dispatch until `git -C ~/workspace/kiri status --short` is clean of `src/ui/` changes. C's line numbers are written against the founder's uncommitted tree as read on 2026-12-03 and will move.

## Jobs

| Job | Title | Kind | Owns | Depends on | Wave |
| --- | --- | --- | --- | --- | --- |
| A | The bar's surface, shared and fading | QML, Lua | `modules/koompi/bar/**` except `SysTrayItem.qml`, `Workspaces.qml`, `WindowActionsMenu.qml`; new `services/BarSurface.qml`; `hypr/hyprland/rules.lua` (two layer rules); `docs/agents/theming.md` (the scheme's new tokens, the registry, the runtime file); `tests/test_bar_contrast.sh`, `tests/test_bar_menu_glass.sh`; new `tests/test_bar_surface.sh`, `tests/test_bar_tone_fade.sh` | none | 1 |
| D | ChatGPT sign-in ends with a model | Python, QML | `scripts/ai/chatgpt_auth.py`; `services/ChatGptAccount.qml`; `modules/settings/ai/ChatGptProvider.qml`, `modules/settings/ai/endpoint-form.js`; `modules/common/Config.qml` (one key, `ai.planModel`); `modules/common/Persistent.qml` (one flag, the first-sign-in note); `docs/agents/ai.md`; `tests/test_ai_chatgpt_auth.sh`, `tests/test_ai_settings_providers.sh` | none | 1 |
| G | Tray icons you can tell apart; a low-battery notice that leaves | QML | `modules/koompi/bar/SysTrayItem.qml`; `services/Battery.qml`; `services/Notifications.qml` (only if a withdraw function is missing); new `tests/test_tray_icon_tint.sh`, `tests/test_battery_low_notice.sh` | none | 1 |
| B | The island on the bar's surface, and its tab | QML | `modules/koompi/island/**`; new `modules/koompi/bar/BarCutFill.qml`; `modules/common/IslandOptions.qml` (key `tab`), `modules/settings/interface/IslandSection.qml` (one switch); an optional colour property, default unchanged, in `modules/common/widgets/{StyledProgressBar,StyledTextInput,ToolbarTextField,StyledToolTip}.qml` and `modules/koompi/aiChat/ThinkingIndicator.qml`; `tests/test_island_shell.sh`, `test_island_peek.sh`, `test_island_ask.sh`, `test_island_day.sh`, `test_island_media.sh`, `test_island_lyrics.sh` (only where one asserts a colour that changes); new `tests/test_island_bar_surface.sh` | A | 2 |
| E | Automatic: ChatGPT when online, this computer otherwise | QML, JS | new `services/ai/AutoRoute.qml`; `services/ai/ModelRegistry.qml`, `services/ai/Requester.qml`, `services/Ai.qml` (wiring only, each stays under its cap); `services/ai/request-errors.js`; `modules/koompi/aiChat/composer/ModelPicker.qml`, `modules/koompi/aiChat/composer/ChatStatusBar.qml`; `modules/settings/ai/ChatGptProvider.qml` (the switch); `docs/agents/ai.md`; `tests/test_ai_model_picker.sh`; new `tests/test_ai_auto_route.sh` | D | 2 |
| F | The assistant window says less | QML | `modules/koompi/aiChat/**`; `modules/koompi/intelligence/**`; `services/ai/ToolRunner.qml` (wording of tool lines only); `docs/manual/09-the-assistant.md`; `tests/test_assistant_window.sh`, `tests/test_ai_correction.sh` (only where one asserts a line that changes); new `tests/test_assistant_plain_lines.sh` | E | 3 |
| I | The tray in one button, every app named | QML | `modules/koompi/bar/{SysTray,SysTrayItem,SysTrayMenu,SysTrayMenuEntry}.qml` and new files there for the button and its list; `services/TrayService.qml`; `modules/common/Config.qml` (the `tray` block); `tests/test_tray_icon_tint.sh` (row assertions only); new `tests/test_tray_one_button.sh` | A, G | 2 |
| H | The right panel follows the bar, clean, with room for notifications | QML, Lua | `modules/koompi/sidebarRight/**`; `modules/koompi/controlCenter/**`; `hypr/hyprland/rules.lua` (one layer rule); an optional colour in `modules/common/widgets/{Notification*,StyledSlider,DialogButton,DialogListItem,MaterialTextField,GroupButton,StyledIndeterminateProgressBar}.qml`; `tests/test_control_center.sh`, `tests/test_notification_center.sh`, `tests/test_sidebar*.sh` (colour or height assertions only); new `tests/test_right_panel_bar_surface.sh` | A, B | 3 |
| C | Kiri's pill in the bar's tone | Rust | in `~/workspace/kiri`: `src/ui/theme.rs`, `src/ui/styles.rs`, `src/ui/voice.rs` (the pill's colours, namespace and fade only), `docs/` where the pill's colours are described | A; the founder's Kiri commit | blocked |

All paths under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `tests/`, `docs/` or `~`.

Disjoint by wave:

- Wave 1 (A, D, G): `bar/SysTrayItem.qml` is G's alone inside A's folder. Nothing else meets.
- Wave 2 (B, E): B has `aiChat/ThinkingIndicator.qml` (one optional property), E has `aiChat/composer/{ModelPicker,ChatStatusBar}.qml`. Ask's route label lives in `island/pages/ask/AskView.qml`, which is B's: B gives it the fade (M4); E changes what `Ai.getModel()` answers and does not touch it. If E finds Ask needs a change to show the fallback line, E reports it and the lead makes it after B lands.
- `docs/agents/ai.md` is D's, then E's (E's base contains D).
- Wave 2 adds I: the tray files in `bar/` (A's folder; A has landed) and `services/TrayService.qml`, `Config.qml`'s `tray` block. B's `bar/BarCutFill.qml` is a new file. Nothing meets.
- Wave 3 (F, H): F takes all of `aiChat/**` after B and E have landed; H takes `sidebarRight/**`, `controlCenter/**`, the shared notification and dialog widgets and one line of `rules.lua` after B. Nothing meets.
- `modules/settings/BarConfig.qml` is the founder's (uncommitted); I reports any edit its Tray section needs and the lead makes it after the founder commits.

`docs/navigation.md` belongs to the lead at close (the founder's uncommitted work is in it). Each job's report gives the paragraph it would add.
Translation JSON files belong to nobody; the lead adds and deletes keys at merge.
`README.md` belongs to the lead (Close).
`~/.config/koompi/TODO.md` belongs to the lead.

Merge order: G, A, D (wave 1, smallest first); then I, B, E (wave 2, each rebased on what landed); then H and F; C into Kiri when it comes.

## Verify (lead, per job)

Re-run the job's own tests and its acceptance list, then the suite, and read the job's screenshots and frame sequences.
A worker's "done" is a claim.

- A: in a nested session with a bright wallpaper in dark mode, put a window against the bar and take it away: text, icons and background change together; nothing flashes clear. `cat` the runtime file before and after. Confirm no file of the founder's nine is in the diff.
- B: every island page and a peek over a bright and a dark wallpaper, dark and light mode, with a window under the island; the seam at the bar's edge; a page switch; fullscreen on and off (the morph); a bottom bar.
- D, E: `grep -rn "api.openai.com\|auth.openai.com" tests/` shows only stand-in overrides; the tests' logs show no request left the machine; no real credentials file was read (`~/.local/state` and the keyring untouched).
- E: with the stand-in: online and signed in answers "Using ChatGPT plan"; offline answers on this computer; the fallback line appears once and the message is not sent twice to the plan.
- F: the model's name once at rest; a tool call as one plain line; no badge on a greeting.
- G: the three fixture icons, read as pictures.
- I: the fixture apps in the list by name in their own colours; the bar shows the button and the input method; pin and unpin; a config with the old default merged and read back.
- B (the tab): at rest in the four cases, enlarged; a click beside it reaches the window below; open, close and a peek as frames.
- H: the panel beside the open island in the four cases, glass and solid; a notification popup unchanged; the keyboard walk.
- C: `cargo test`, `cargo clippy`; the pill over a nested shell's glass bar, and with no shell running.
- After each wave: shell log free of `TypeError`, `ReferenceError`, `Binding loop`, `is not a type`.

## Deploy (lead only, on the founder's word)

The live host is a separate step from the repository, and a repository pass is not proof the live desktop works.

1. Never while the session is locked: `./setup update` restarts the shell, and that kills the lock screen. Check `loginctl show-session "$XDG_SESSION_ID" -p LockedHint` says `no`.
2. `./setup update` pulls the checkout's tracked branch before it copies. Know what it will pull. The founder's nine files are set aside for the copy and put back, as on 2026-12-03.
3. `./setup update --only-files -y`. Nothing in `shell-services/` changes. `rules.lua` is stock config and is copied; confirm `hyprctl configerrors` is empty after.
4. Check on the live desktop, with the founder:
   - the bar goes glass to solid and back as a window meets it: one fade, text included;
   - `Super+M`: the island is the bar's colour on every page; a volume change peeks in the bar's colour;
   - fullscreen a window with the island open: it morphs to a card;
   - the tray icons are recognisable;
   - `cat "$XDG_RUNTIME_DIR/koompi-bar-surface.json"`;
   - `Super+A`: the model's name once; a tool call reads as one line.
5. The founder's live steps (nobody else's):
   - Settings, AI, "Continue with ChatGPT" with the real account; the note shows once;
   - the model list appears; the founder picks one; "Manage usage" opens ChatGPT's usage page;
   - `Super+O`, a question: the label says "Using ChatGPT plan" before Enter and on the answer;
   - Wi-Fi off, a question: answered on this computer, and Automatic's row says "Offline";
   - write down what differed from the stand-in (scopes, the list's fields, any error body) for `~/.config/koompi/TODO.md`.
6. Kiri (C) is installed from its own repository by the founder's usual route; it needs A deployed first. Dictate once over the glass bar and once with a window against the bar.

## Close

When the campaign ends: write this campaign's paragraphs into `docs/navigation.md` (the island's and the bar's sections, the assistant's model routing) once the founder's work there is committed; add a row to the README's Status table; set the design doc's status line; delete or rewrite the M3 line in `~/.config/koompi/TODO.md` and carry what stays open (Kiri's glass step if not taken, dictation as an island peek, and the follow-ups in the job reports); move this directory's campaign files to `archive/2026-12-03-bar-surfaces/`; send platform traps to the vault's `koompi_de_gotchas`.

## Result (lead)

- Wave 1 landed: G and D on 2026-12-03 (lead commit `65446ab1f` keeps a transient notice out of the saved list), A with a lead fix to `test_bar_tone_fade.sh` (`8577b8aa5`: the tone flip's own config write was a 20-60 ms frame inside the fade; TODO has the Config write itself).
- E landed with the lead's nine translation keys and `ExtraModels` refusing the id "auto" (`ca61171ad`). Suite on `ca61171ad`: 242 passed, 2 skipped, 2 failed (the baseline's audiod pair); no QML errors in the log.
- B and I dispatched on `8577b8aa5`.
- F dispatched on `7751c1963`, beside B, with `aiChat/ThinkingIndicator.qml` left to B.
- 2026-12-03 17:13 the machine powered off (a `poweroff` from the session, battery near empty); 23:08 to 08:32 it slept on idle; twice the Wi-Fi dropped and the workers stopped (EAI_AGAIN). Workers resumed each time; nothing committed was lost. `heavy.sh` now holds a sleep inhibitor while a run holds the lock (idle sleep only: the screen still locks, a lid still sleeps), and new runs pause on battery at 30%.
- I landed (`8c7657fab`..`be98cf0a7`) with three lead commits: I's linked-leaf merge rule, its jq program moved whole to `update-lib.sh` so `update` shrinks 688 to 664 (`7f82d5ede`); the two strings in 14 languages and the manual's tray line (`a0996bb6b`); and a lead-requested fix from I, the chevron as wide as the bell and the attention dot clear of the arm, which read as a check mark (`be98cf0a7`). Suite on land: 242 passed, 2 skipped, 3 failed (the audiod pair, and `test_lock_pam` once: its probe's `completed` line missing; 1 of 3 reruns, 0 of 12 bare probes, unrelated to I; in TODO). Deferred: the BarConfig label ("Pin new apps to the bar", the founder's WIP file) and I's `navigation.md` paragraph.
- B landed (`98e292a64`, `bd71ecccb`, `1be1becc3`) with two lead commits: the two strings in 14 languages, the manual's tab paragraph and the theming guide's BarCutFill bullet (`18211f62b`); the stopwatch's splits and Ask's approval note in `subtext`/`fg`, since the accent as text read 4.06-4.24:1 on flipped glass over the wallpaper (`c8063ed18`; A's `tintOver` left alone: taking the accent into it lifts the other tone's glass off its 0.3 floor, which `test_bar_contrast` holds). Suite on land: 243 passed, 2 skipped, 3 failed (the audiod pair and `test_ai_browser_tool` once: a Chrome profile still being written at cleanup; passed twice alone). The island tests and `test_qml_layering` pass with the fix. Open from B in TODO: the clock widget under the glass, the solid rule once not turning, the first open's 165-223 ms frame. Live checks: Super+M and Esc on a real keyboard. Deferred: B's `navigation.md` paragraphs.
- F landed (`8ce458743`..`024fe4cc9`, seven commits; the last on the lead's two calls: an answer whose sources are all unscored carries the grey mark after a lookup and no chip, the grounding meter goes, and a fenced call's line reads "Details" instead of repeating ToolRunner's sentence) with two lead commits: F's edits to `test_ai_model_picker` and `test_ai_auto_route` (`216d16ce6`), and its 18 strings in 14 languages (`f1dd6bcc3`). Suite on land: 245 passed, 2 skipped, 2 failed (the audiod pair). Left in TODO: `ToolActivityRow`'s raw name, `computeGrounding` for the trust ledger. Deferred: F's `navigation.md` sentence.
- H checked in its tiles (2026-12-04): lead chose the fill-square fix for a lit icon (flipped accents fell to 2.2-2.9:1 on a lit plate), tracks on `element`, and OK'd four rows of tiles (three under 1000 px) with "N more" and one-line sliders.
- H's "Security Test Removal" flag (2026-12-04 18:37) checked: it was H making its own scratch `run-no-e2e.sh` a no-op after the lead dropped its full-suite step. No repo test is deleted; `test_control_center.sh`'s assertions are rewritten for More, not removed. One check narrowed (the words line no longer reads Night Light and Dark mode), and H was asked to read them again once More is open. H's two strings ("%1 more", "No output"; "No output device" orphaned) are keyed in `$S/h-translations.json`.

_The rest to be written._

## Results, 2026-12-05 (landed on dev at 42a9d1053, deployed live 00:12)

- H, K, L, M, N, J landed with the lead's keycap edit and the translations. Suite on land (`land-all-suite.log`): 252 passed, 2 skipped, 3 failed: the audiod pair (baseline) and `test_overview_tiling.sh`, which passed alone.
- Crash on `focusedmon` to a monitor with a fullscreen window: quickshell 0.3.2 `completeWindow()` dereferences a window our QML hid mid-build. Not the Qt upgrade. Fixed in `IslandWindow.qml` (visibility reads `island.screen`); nested proof: dev crashed twice, the fix survived 75 focus pairs. No test in the suite yet; worker P's report is at `/home/userx/.tmp/P-handoff/P-report.md`.
- Live carries the founder's desk-walk WIP (it matched the main checkout before this deploy), so the deploy ran from the main checkout as is.
- Open: O not dispatched; `docs/navigation.md` paragraphs wait on the founder's WIP; dev not pushed.

## Results, 2026-12-05 later (dev at 1577ce173, deployed 04:28, pushed)

- O (one notice) landed and deployed 01:58: suite 253/2/3 (audiod pair + settings_knobs_read, fixed by dropping the toast's monitor control).
- R (cuts 1, 2, 3, 8, 9) landed and deployed 03:24: suite 254/2/4; displays_rate passed alone; cheatsheet_layout's scroll assertion relaxed for tall screens.
- S (cuts 4, 5, 6, 7: fixed palette, desktop widgets, overlay, dock) landed and deployed 04:28, `koompi-migrate run` applied the palette live. Suite 253/2/6: audiod pair; displays_scale and overview_tiling passed alone; session_autostart was a real fault (the palette migration failed in a home with no shell; fixed); right_panel_bar_surface retargeted (Text colour is 8-bit). The six reran green alone; the full suite was not rerun after those fixes.
- Lead changed RippleButton/GroupButton toggled defaults to the neutral selected tokens.
- Open: island worker P (half logo in the bar, island below, no seam; founder's direction 2026-12-05); cut 10 (waffle) waits on the founder's WIP; founder-file edits from R and S reports; navigation.md paragraphs; orphaned strings (R 17, S 98, O 3); Plasma edition still wallpaper-coloured; unidentified sliders-style icon on the live bar.
