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
- 2026-12-12 lead: Rithy: "use Rust, when we possible" (now a standing rule, in memory). H1 stays bash: it is about 40 lines of glue around `systemd-run` and `qs` on the login path, and the `koompi-shell` package builds no Rust but the globalmenu daemon (`PKGBUILD:96`), so a Rust supervisor would leave packaged logins with no shell. It moves into Rust once phase 2 makes one Cargo workspace that both routes build; add that to the roadmap at the merge.
- 2026-12-12 lead: H1 reported (`d477d456b`, `fa323edf8`, `ac0fc1a38`; 4 files +302 -4). Read start_shell.sh. Found by the worker and accepted: Quickshell 0.3.2's own crash handler relaunches in place under the same pid (and leaves a reporter), so the supervisor runs qs with `QS_DISABLE_CRASH_HANDLER=1` (the variable is in the qs binary); also `take_over`, which TERMs an older supervisor so a Ctrl+Super+R racing a restart cannot leave two shells. Re-ran test_shell_restart, shell_unit, lock_survives_restart, shell_start, file_length, qs_isolation, manual_references: rc=0. test_shell_restart on the base script: rc=1, 16 FAILs. Roadmap: phase 2 gets the Rust line, phase 3 notes H1 built ahead. Merged into dev; full suite next.
- 2026-12-12 lead: full suite on dev `bd3fe1501`: 300 passed, 2 skipped (hypridle live lock, kiri dictation), 1 failed: `launcher_card` (known flake; a 76 ms frame and a missing tip). Rerun alone twice: one 85 ms frame, then rc=0; the tip failure did not come back. Nothing H1 touches. Deploy next, by Rithy, unlocked.
- 2026-12-12 lead: Rithy deployed `0b43aa976` (13:01). Checked: configerrors `[""]`; one `koompi-shell-*.scope` holds `start_shell.sh --in-unit` (1568388) and its `qs -c koompi` (1568397), which runs with `QS_DISABLE_CRASH_HANDLER=1`; the owner token in `$XDG_RUNTIME_DIR/koompi/shell-supervisor` is this Hyprland instance and pid 1568388; IPC answers; `last-good-commit` is `0b43aa976`; the installed start_shell.sh matches the repo. No new errors in the shell log. Pushed dev and main; worktree and branch removed; campaign archived.
