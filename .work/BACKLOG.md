# Campaign: the December wave

Goal: the founder, 2026-12-09, on Omarchy 4.6: "make our UI and UX stay intact, if not improve", then "consult with Fable then decide ... Nothing needs to be decided on me", then "do that and send the task to the subagent to implement".
Decided in `docs/design/omarchy-4.6-2026-12.md` and ordered in `docs/roadmap.md` ("Next: the December wave"). This wave is items 1 to 6. Items 7 (snapshots on the git route) and 8 (displays by monitor identity, with resolution, rotation and mirror) are the next wave.
Lead: the Opus main session, which dispatches, verifies, merges, pushes and deploys.
Workers: Opus, one job each, each in its own git worktree cut from `dev`. Rules: `jobs/CONTRACT.md`.
The previous campaign is in `archive/2026-12-07-clean/`. Its wave 2 waits on the 22 Part 3 decisions in that folder's `AUDIT.md`.

## Baseline

- **Full suite on `d2070fd2f`** (lead, 2026-12-09 20:50-22:20, in a worktree with the shapes submodule): 281 passed, 2 skipped, 2 failed.
  - Failed: `test_assistant_window_card.sh`, where `koompi-shelld` exited 1 in the probe and restarted, and `test_launcher_card.sh`, a known flake.
  - Skipped: `test_hypridle_logged.sh` (needs `KOOMPI_TEST_LIVE_LOCK=1`) and `test_island_dictation_session.sh` (needs `KIRI_BIN`).
- **Known flakes:** `test_launcher_card`, `test_overview_tiling`, `test_search_quicklook`, `test_lazy_surfaces`, `test_one_notice`'s Reduce Motion fade, and any probe shell that vanishes with nothing in its log (the Qt 6.12.1 mismatch).
- **In flight at dispatch:** the lead's per-monitor scale change (uncommitted in the main checkout: `display_scale.lua`, `display-scale.js`, `test_display_scale_default.sh`). Its suite runs on the main tree, so the workers' worktrees do not have it.

## Jobs

| Job | Title | Owns | Depends on |
| --- | --- | --- | --- |
| D1 | The power key opens the session screen | one bind in `keybinds.lua`, the logind drop-in and its install lines, the `navigation.md` row | none |
| D2 | Say it is ours, and one name | `UPSTREAM.md`, `README.md`, `docs/manual/**`, About, name-only files, `translations/*.json` | none |
| D3 | Clipboard history pastes, and keeps no secrets | `Cliphist.qml`, `ClipboardRows.qml`, the `cliphist store` lines in `execs.lua`, a store wrapper | none |
| D4 | Notices hold back over fullscreen; Do Not Disturb means it | `notice-rules.js`, the `peeks` call in `Notifications.qml`, notification lines in `navigation.md` | none |
| D5 | The desktop survives a memory-hungry job; video holds off idle | shell start and restart paths, `session.slice` drop-in, `hypridle.conf` if needed, the idle-inhibit test | none |

- **Merge order:** D1, D4, D3, D5, D2.
  - D2 goes last, because it owns the translations, and the lead adds the keys D1, D3 and D4 name.
  - `docs/navigation.md` is touched by D1, D3 and D4 in different rows.
- **After the merge:** one full suite, then deploy while unlocked (`LockedHint=no`), then push `dev` and fast-forward `main`.
- **Founder steps (sudo):** D1's logind drop-in, and anything D5 needs under `/etc`.

## Log

- 2026-12-09 lead: the clean-up campaign was archived to `archive/2026-12-07-clean/`. The December wave was planned on `dev` at `4b05d4522`, and D1 to D5 were dispatched.
- 2026-12-09 lead: the per-monitor scale default `b3b8823d4` (suite 283 passed, 2 skipped, 1 failed: its own test's temp-dir bug, fixed and passing) deployed while unlocked: setup rc=0, files match, no configerrors, module loaded, shell log clean. Pushed dev and main. Workers' base `0dacc62eb` predates it; merges go onto `b3b8823d4`.
