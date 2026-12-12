# H1. The shell restarts itself after a crash

Rules: `jobs/CONTRACT.md`. Plan: `docs/design/self-healing-2026-12.md` lines 24 and 36-40.

## The fault

`dots/.config/hypr/hyprland/scripts/start_shell.sh` runs `qs -c koompi` once, in a transient scope `koompi-shell-<n>.scope` under `session.slice` (December wave, D5). If the shell dies after its first 15 s, nothing brings it back: no bar, no notifications, no polkit or password prompts until the next login. An alert shows only for a failure in the first 15 s.

## Decided (the lead with Fable, 2026-12-12)

A supervisor loop in `start_shell.sh`'s `--in-unit` branch, **not** the plan's `koompi-shell.service`: a service would lose the caller's environment and stdout (`tests/test_shell_unit.sh` requires both), and a nested test shell under the same user must stay separate (`sdata/lib/common.sh` `session_pids`). Every stop path sends a plain SIGTERM by name and never escalates (`common.sh` `stop_processes`, `libexec/update-lib.sh`, `libexec/update`), so they need no change. Check each of these claims.

Rules:

1. **Scope.** Loop only in the `--in-unit` branch. The fallback when no unit can be made stays one run, with today's under-15 s alert and exit status.
2. **No restart** on exit 0, 143 (SIGTERM, every deliberate stop), 130 or 129. The loop exits with that status and raises no alert.
3. **Restart on everything else:** crash signals (139, 134, 135, 132, 136), any other non-zero exit, and 137 (`OOMPolicy=continue` keeps the supervisor alive through an OOM kill of `qs`).
4. **Before each restart,** sleep 1 s, then:
   - Hyprland must answer (`timeout 2 hyprctl version`, a real call: a stale socket file proves nothing). If not, exit silently: logout exits the compositor first (`koompi-logout`), and the next login starts the shell itself (`execs.lua:5`).
   - This supervisor must still own the shell. At start it writes a token (`$HYPRLAND_INSTANCE_SIGNATURE $$`) to `$XDG_RUNTIME_DIR/koompi/shell-supervisor`; if the file no longer holds its own token, exit 0. Without this, a reload landing in the 1 s finds no `qs`, starts a new scope, and there are two shells. A token, not `flock`: a held lock is inherited by every app the shell launches.
5. **Limit.** On the 5th restart within 120 s, stop and raise the existing `alert`: "keeps crashing (status N). Ctrl+Super+R tries again. See: qs log -c koompi" (that bind runs `koompi-reload`, a fresh scope and count). In the unit, this replaces the under-15 s alert. Log each restart with `logger -t koompi-shell`.
6. **Under the lock:** the same rules, no deferral; a restart stops nothing, and the new shell reads `lock-state.json` and locks at once (`modules/koompi/lock/Lock.qml`, `tests/test_lock_survives_restart.sh`). Past the limit, while `lock-state.json` names this Hyprland instance, retry every 30 s instead of stopping, or the seat stays on Hyprland's "lockscreen app died" screen until a TTY login.
7. **Crash toast:** no change expected. `koompi-crash-watch` waits up to 30 s for a notification owner, so the restarted shell shows the toast. Confirm in the code and say so.

Not in this job: the still image during a restart, `koompi-shelld` as a service (roadmap phase 3).

## Owns

- `dots/.config/hypr/hyprland/scripts/start_shell.sh`;
- `tests/test_shell_unit.sh` and any new `tests/test_shell_restart*.sh`;
- the H1 lines of `docs/design/self-healing-2026-12.md` (say it is built, and why a supervisor rather than a service), and a sentence in the manual where it describes what happens if the desktop's bar disappears, if such a place exists (`docs/manual/`).

## Done means

Tests with a stub `qs` and `hyprctl`, against a user manager of the test's own as `test_shell_unit.sh` does, each failing on the old script:
- `qs` exits 139 once: one new shell, in the same scope, no alert;
- it exits 139 every time: five restarts, then one alert, then nothing more;
- SIGTERM (a reload) during a run: no restart, no alert, exit 143;
- a second `start_shell.sh` during the 1 s back-off (a reload racing a crash): exactly one shell afterwards;
- `hyprctl` fails (Hyprland gone): no restart;
- past the limit with `lock-state.json` naming this instance: it keeps retrying (check one retry with a shortened interval through an env knob the test sets, or say why not).

Every existing case of `test_shell_unit.sh`, `test_lock_survives_restart.sh`, `test_update_*` that restarts the shell, and the static tests pass. In the report: what Rithy should see on the live desktop when the shell is killed with `kill -SEGV` (the lead will decide whether to ask for that).
