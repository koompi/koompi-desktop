# Campaign: self-healing H1, the shell restarts itself

Goal: the founder, 2026-12-12: "ok, go ahead" to the lead's pick of next work: the shell restarts itself after a crash (`docs/design/self-healing-2026-12.md` H1), pulled ahead of roadmap phase 3. The still image and `koompi-shelld` as a service stay in phase 3.

Lead: the Opus main session. One Opus worker in its own worktree cut from `dev`. Rules: `jobs/CONTRACT.md`.

The previous campaign (items 7 and 8) is in `archive/2026-12-12-items-7-8/`.

## Baseline

- **Full suite on the items 7 and 8 merge** (`99b529dd2`, 2026-12-12): 296 passed, 2 skipped, 3 failed: `launcher_card` (known flake), and `qs_isolation` and `keyboard_settings_choices`, both fixed in `c843ac58f` and rerun rc=0. Since then: `b65be59fe` (a fullscreen window is never dimmed, `test_fullscreen_no_dim`).
- **Known flakes:** `test_launcher_card`; `test_overview_tiling`; `test_search_quicklook`; `test_lazy_surfaces`; `test_one_notice`'s Reduce Motion fade; `test_keyboard_bar_search_overview`'s tray Escape; a probe shell that vanishes with nothing in its log.

## Jobs

| Job | Title | Owns | Depends on |
| --- | --- | --- | --- |
| H1 | The shell restarts itself after a crash | `start_shell.sh`, `test_shell_unit.sh` and new restart tests, the H1 lines of the self-healing plan, a manual sentence | none |

- **After the merge:** one full suite, then deploy while unlocked (the founder runs `./setup update --only-files -y`; the lead's own run is refused by the permission check), then push `dev` and fast-forward `main`.

## Log

- 2026-12-12 lead: Fable decided a supervisor loop in `start_shell.sh` over the plan's service unit; its rules are in the job file. Checked: `stop_processes` never escalates past SIGTERM (`common.sh`), Ctrl+Super+R runs `koompi-reload` (`keybinds.lua:97`), `koompi-crash-watch` waits for a notification owner (`:61-68`). H1 dispatched on the plan commit.
