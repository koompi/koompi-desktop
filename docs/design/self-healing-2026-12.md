# A desktop that heals itself and gets better: plan

Status: **plan only**, written 2026-12-08. Nothing below the "already heals" section is built. Facts checked against the tree at `365773c0a` and the founder's machine on 2026-12-08.

Goal: two loops.

- **Heal, on the machine, in minutes, with no one involved.** A known fault is noticed and fixed by itself, with a small note at most. The note follows the design rule "defaults over options": no question when the fix is safe.
- **Improve, across machines, in days, with Rithy approving.** Each fault found once becomes a check that catches it everywhere after. Agents may propose fixes, but no code reaches a machine without the suite and a person's yes.

## What already heals

- **Hyprland crashes.** `koompi-session` restarts the KOOMPI desktop (`dots/.local/bin/koompi-session:181-197`), locked if it was locked. Three crashes in ten minutes start safe mode; five end the session.
- **The shell's services.** `ShellServices.qml:201` restarts `koompi-shelld` with backoff (3, 6, 12, 24 s).
- **Small daemons.** The crash watcher, the portal, LiteRT and touch gestures are user units with `Restart=on-failure`.
- **Program crashes.** `koompi-crash-watch` shows one toast per crash; its click runs `koompi-crash-diagnose`, which asks the local model about the crash (`docs/agents/crash.md`).
- **Diagnosis.** `koompi doctor` (`koompi-health`) checks the session and changes nothing.
- **Old state on existing machines.** `koompi-migrate` runs one-time fixes.
- **Going back.** `koompi-snapshot` and `koompi-factory-reset` exist, but see H2: on most machines there is nothing for them to go back to.

## What broke recently, and what would have caught it

| Fault (when) | What the user saw | Heal | Check that stays |
| --- | --- | --- | --- |
| The shell dies after its first 15 s | No bar, no notifications, no password prompts until the next login. `start_shell.sh:19-21` runs `qs` once and only alerts on a fast failure. The crash toast waits 30 s for a notification server that is gone. | H1 | test: kill `qs`, the bar is back |
| Updates refused in silence (B222, since 2026-10-30) | Nothing: the machine just stopped updating | H4 | doctor: last good update older than 14 days |
| A font replaced under the running shell (2026-12-07) | Garbled text ("wrong khmer") until the shell restarted | H3 | doctor: a font file the shell has mapped is gone |
| Quickshell built for Qt 6.12.0, Qt 6.12.1 since 2026-12-04 | Nothing yet; Quickshell warns it "is likely to cause crashes" | H3 (report; the fix is a rebuild) | doctor: Quickshell's Qt matches the system's |
| A Hyprland update drops the swipe plugin (`execs.lua:7-9`) | The wallpaper slides only after the swipe ends | H3 | doctor: plugin built for this Hyprland |
| An orphan clean-up nearly removed what `kiri` links and builds with (2026-12-07, 12-08) | A program fails to start, or a build fails | H3 | doctor: every ELF in `~/.local/bin` resolves (`ldd`) |
| Hyprland's donation window (monthly until 2026-12-08) | A window KOOMPI did not choose | Fixed `7389bff3e` | `test_nested_hyprland_quiet` reads the shipped config |
| An update that breaks the desktop | Today, a broken desktop: no snapshot is taken before an update, snapper is not installed here, and ISO installs never run `post_install.sh` | H2 | the ISO test boots, updates and rolls back |
| CI's Tests workflow off since 2026-08-28 | Nothing: no push is checked except by hand | I1 | the workflow runs on every push |

## Loop 1: heal

**H1. The shell restarts itself.** Built 2026-12-12: `start_shell.sh` stays in the shell's `koompi-shell-<n>.scope` as its supervisor (`tests/test_shell_restart.sh`).

- Any exit is restarted after 1 s except a clean one, a SIGTERM (every reload and update stops the shell so), a hangup or Ctrl+C. An OOM kill is restarted too. Before each restart Hyprland must answer, and no newer start may have taken the shell over.
- After five restarts in 120 s it stops, and Hyprland's alert, which needs no shell, says `Ctrl+Super+R` tries again. While locked it tries every 30 s instead, and the new shell locks at once from `lock-state.json`.
- Quickshell's own crash handler is off in the unit. It relaunched a crash in place, unseen by the supervisor, and opened a crash window of its own. The crash toast is `koompi-crash-watch`'s, shown once the restarted shell owns the notification name.
- A supervisor, not the `koompi-shell.service` first planned: a service would lose the caller's environment and stdout, and a nested test shell under the same user must stay separate. Every reload path already stops the shell with a plain SIGTERM, so none of them changed.
- The still image during a restart, and `koompi-shelld` as a service, stay in roadmap phase 3.

**H2. Snapshot before every change, and go back when it fails.** This is the safety net that makes every other automatic fix safe to try.

- `koompi update` takes a snapper pre/post pair around each update, on every install that has btrfs: ISO, setup and the git one-liner.
- After an update, a post-check runs: Hyprland starts with no config error, the shell answers its IPC, and `koompi doctor` has no failure. If it fails, the system goes back to the pre snapshot by itself and shows one notice that says so.
- grub-btrfs lists the snapshots at boot. `koompi-snapshot-notify` already tells the user when a booted snapshot is running.
- This closes the TODO line "ISO installs skip `post_install.sh`", which also leaves `koompi-factory-reset` refusing.

**H3. `koompi doctor --fix`.** Every check is a pair: one known fault and one known fix. Doctor runs at login and once a day.

- A fix that needs no root runs on its own and writes one line to `~/.local/state/koompi/logs/health.log`.
- A fix that needs root shows one notice with one button, which runs it through polkit.
- Doctor never touches `~/.config/hypr/custom/` or user files, and nothing it does is beyond what `koompi update` could undo.
- The first checks are the table's.

**H4. An update that cannot update says so.** `update.sh` records the time of its last good pull. Doctor raises a notice when that is more than 14 days old, with the reason the updater last gave. B222's machines would have been found in October.

## Loop 2: improve

**I1. CI back on, plus a nightly full suite.** `gh workflow enable Tests` covers what can run on GitHub. The nested-compositor suite runs every night on a reference machine through `heavy.sh`, not on the founder's seat. A flaky test gets an owner and a date, or is fixed: `test_launcher_card`, `test_one_notice`, the tray part of `test_keyboard_bar_search_overview`, the overview drag, and `test_lock_pam`.

**I2. Every incident leaves a check.** A fix is not done until it adds a test that fails without it. If the fault was in a machine's state rather than in the code, it also adds a doctor check. This is how the system improves: the list of things that can no longer go wrong unnoticed only grows. The donation window today is the pattern: `365773c0a` fails on the old config.

**I3. Reports, if the user agrees.** The crash toast and doctor's notice get a "Send to KOOMPI" button. It sends the crash signature (program, signal, top stack frames), the KOOMPI commit and `koompi doctor`'s output, and nothing from the user's files. It goes to the place D2 picks. Identical signatures from many machines become one issue with a count.

**I4. An agent triages; a person ships.** A scheduled agent reads new reports and the nightly failures. For each, it:

1. reproduces the failure in a nested session, as `test_island_keys.sh` does;
2. writes the failing test, then the fix, on a branch;
3. runs the suite through `heavy.sh`;
4. opens a PR with the evidence.

Rithy merges; releases go the usual way (`release-path` memory). The agent never deploys, never runs on a user's machine, and never edits the vault worklog; that follows `AGENTS.md`.

## Never automatic

- Deploying code no person approved.
- Deleting user data, removing packages, or emptying the Trash.
- Changing `~/.config/hypr/custom/` or anything else the user owns.
- A fix not on doctor's list. An unknown fault is reported, never guessed at.

## Waves

1. **H1** (shell unit, restart-while-locked test) and **I1** (CI on; nightly suite on a reference machine). Small, and they stop the worst outage.
2. **H2** (snapshots around updates, post-check, automatic rollback, the ISO path), tested by `iso-install-test.yml` on GitHub, not on the founder's machine.
3. **H3 and H4**: doctor `--fix` with the first six checks, the daily timer and the stale-update notice.
4. **I3 and I4**, once D1 and D2 are decided and H2 is in, so there is something to fall back on.

## Open decisions

- **D1.** Are reports opt-in (asked once, at first run), or off with the button only on the crash toast?
- **D2.** Where do reports go: GitHub issues, which are public, or a KOOMPI Cloud endpoint, which is private and needs a service?
- **D3.** May a doctor fix that needs no root run without asking? The plan says yes, with a log line.
- **D4.** Does a failed post-update check roll back on its own, or ask first? The plan says on its own, then say so.
- **D5.** Which machine runs the nightly suite? It cannot be the founder's seat.
- **D6.** How far may I4's agent go: a PR, or only an issue with a reproduction?
