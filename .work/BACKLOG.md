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
- 2026-12-09 lead: D4 reported (`39bc9b1d7`, `6822e0caa`; 6 files +399 -15). Re-ran test_notice_rules (36 checks, all pass) and file_length in its worktree; its heavy tests go to the merged suite. Merged into `dw-merge` (scratchpad worktree) on `9fb870ab9`, plus lead `c43f3ad8d`: the peek's own onSilentChanged handler went (it ended desktop alarms already peeking; holdBack does the holding). Follow-ups for TODO: the new-track peek is not held over fullscreen; desktop senders are told apart by app name (spoofable); koompi-snapshot-notify sends with no -a.
- 2026-12-10 lead: D1 reported (`63bec9749`, `d6ee9529d`, `d084c1533`; 8 files +311 -13). Re-ran power_key_logind, sysdefaults, file_length, keybind_descriptions in its worktree: rc=0. Merged into dw-merge, plus lead commit for its cheatsheet follow-up patch and the install doc row (cheatsheet_binds, keybind_descriptions, power_key_logind, file_length rc=0). Founder sudo step after deploy: install the drop-in to /usr/local/lib/systemd/logind.conf.d/ and reload logind; until then a tap still powers off.
- 2026-12-10 lead: D2 reported (8 commits, 51 files +240 -167). Re-ran one_name, translation_keys, file_length, iso_release_tag, iso_profile, manual_references in its worktree: rc=0. Read the About diff. Merged into dw-merge (`3c543f664`); one_name, translation_keys, file_length, cheatsheet_binds, notice_rules rc=0 on the merge. Lead commit for its doc edits (contributing.md, skill, hyprland.md). Pending: koompi-reload:36 "KOOMPI Desktop reloaded" after D5 merges (D5 owns the file). To TODO: .github issue templates still send people to end-4's tracker; UPSTREAM.md's history-archive URL (koompi/ vs rithythul/koompi-desktop-history) unverified.
- 2026-12-10 lead: checked with gh: rithythul/koompi-desktop-history redirects to koompi/koompi-desktop-history (public), so UPSTREAM.md's URL is right.
- 2026-12-10 lead: D5 reported (`52f4e1614`, `2364ce249`; 13 files +581 -24). Re-ran stop_long_names, update_guards, file_length, app_slice, migrations_installed, hyprland_service in its worktree: rc=0 (two of them are mode 644 in git, run with bash). Read start_shell.sh, the slice drop-in, the migration, the keybind. Merged (`aacbe6db8`). Lead commit `72708ac1d`: MemoryLow=1G drop-ins for user.slice, user-.slice, user@.service in koompi-sysdefaults (pkgrel 6), test_sysdefaults extended, navigation.md/oomd comment/fish q alias/koompi-reload text; cgroup2 here has memory_recursiveprot. sysdefaults, one_name, file_length, power_key_logind, terminal_scheme rc=0. Heavy tests (shell_unit, idle_inhibit, lock_survives_restart, reload_while_locked) left to the full suite. Not taken: hypridle.service into session.slice (to TODO), .github/CONTRIBUTING.md's `pkill qs; qs -c koompi` (with the .github line in TODO).
- 2026-12-10 lead: on dw-merge at `72708ac1d` under heavy.sh: shell_unit, idle_inhibit, lock_survives_restart, reload_while_locked, power_key, notice_fullscreen, one_notice rc=0.
- 2026-12-10 lead: D3 reported (`c7160678c`, `96f0f8315`; 10 files +578 -18). The job's "cliphist stores password-manager copies" was false (wl-clipboard 2.3 + cliphist 0.7 already skip them); test_clipboard_secret guards it. Re-ran clipboard_watch, file_length, keybind_descriptions, services_qml_bugs, private_bus, nested_hyprland_quiet in its worktree: rc=0. Read Cliphist.qml. Merged; lead commit adds "Paste" to the 14 translation files (translation_keys rc=0). Known: under Khmer the first letter after a paste is Latin (Hyprland send_shortcut resets the layout group), to TODO. launcher_card fails on base too (70-80 ms frame), already in the baseline.
- 2026-12-10 lead: full suite on dw-merge `cc7ebc7f7` (heavy.sh): 290 passed, 2 skipped, 3 failed (launcher_card as baseline; qs_isolation: the scan did not know with-nested-hyprland.sh, fixed in `34851beba`, rc=0; keyboard_bar_search_overview: tray-list Escape, rerunning on merge and on dev). assistant_window_card, failing at baseline, passed.
- 2026-12-10 lead: keyboard_bar_search_overview passed 2 of 2 on the merge and 1 of 1 on dev `9fb870ab9` (flake, to TODO). dev fast-forwarded to `34851beba`; deployed 02:19 unlocked (LockedHint=no, ws 1): setup rc=0, no configerrors, no QML errors, qs in session.slice/koompi-shell-1167936757.scope, XF86PowerOff bound; `systemctl --user daemon-reload` then session.slice cpu.weight 200, memory.low 805306368. Pushed dev and main. Six worktrees and branches removed after checking each merged and clean. TODO/DONE updated; roadmap marks 1-6 done. Campaign closed for items 1-6; items 7-8 next.
