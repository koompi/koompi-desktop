# Campaign: clean inside and out

Goal: the founder, 2026-12-07: "audit what we don't use and remove what we don't need. the system and the design must be clean both the users' facing and the part that users don't see. make it beautiful both inside and outside."

Planned 2026-12-07 on `dev` at `00368690b`. The audit (five read-only auditors, re-checked by the lead) is `AUDIT.md`. Rithy approved wave 1 (its Part 1 and Part 2) on 2026-12-07; Part 3's 22 decisions are open, and wave 2 waits for them.
Lead: the Opus main session. It dispatches, verifies, merges, pushes and deploys.
Workers: Opus, one job each, each in its own git worktree cut from `dev`.
The previous campaign is in `archive/2026-12-03-bar-surfaces/`.

Rules for every worker: `jobs/CONTRACT.md`. Tools: `tools/heavy.sh`, `tools/shellshot.sh`, `tools/hyprshot.sh`.

## Baseline

- Release 4 suite on `2baef3350` (lead, 2026-12-07 14:41): 268 passed, 3 skipped, 4 failed: `test_audiod_no_socket.sh` and `test_shell_services.sh` (audiod does not build), `test_island_dictation` (the Quickshell probe crash after the Qt 6.12.1 update; passed twice on rerun), `test_launcher_card` (a tip miss; passed twice on rerun).
- Release 5 suite on `00368690b` (the media chip; lead): running, `r5-suite.log` in the lead's scratchpad. Numbers go here.
- Known flakes: `test_overview_tiling`, `test_search_quicklook`, `test_lazy_surfaces`, and any test whose probe shell vanishes with nothing in its log (the Qt mismatch). `test_translation_keys` fails on a branch that adds a string until its key is added.

## Jobs, wave 1

| Job | Title | Owns | Depends on |
| --- | --- | --- | --- |
| W1N | Native code: dead crates out, three shelld bugs | `shell-services/**` but `session/`; `audiod/**`; `globalmenu/**`; `installer/src/**`, `installer/tests/**`; `services/ShellServices.qml`; their tests | none |
| W1S | The shell: dead QML out, six visible bugs | `dots/.config/quickshell/koompi/**` but `ShellServices.qml`; `translations/*.json`; `tests/bench/search/**`; their tests | none |
| W1Y | The system side: upstream leftovers out, five install bugs | `sdata/**`, `setup`, `install.sh`, `diagnose`, `dots/**` outside quickshell, `dots-extra/**`; their tests | none |
| W1R | Tests, docs, CI, repository | `.github/**`, `licenses/**`, `.gitignore`, `README.md`, `docs/**`, `tests/run.sh`, `tests/test_file_length.sh`, `tests/file-length-allow.txt`, three static tests and their live homes | none |

Done by the lead at planning: D4 (`tools/qt_menus.sh` deleted), C-G2 (DONE.md's J37 line).

Merge order: W1R, W1N, W1Y, W1S (smallest conflicts first; the shell last because translations follow every string). Then the lead's translation pass for strings W1N, W1Y and W1R name, one full suite, deploy while unlocked (`LockedHint=no`), push. Package changes (the font, rust, dropped entries, bibata's removal) reach the founder's machine only through a full `./setup update`, which needs sudo: that is the founder's step.

## Log

- 2026-12-07 15:40 lead: bar-surfaces campaign archived to `archive/2026-12-03-bar-surfaces/` (its last entries: release 4 deployed and pushed; the chip deployed, pushed after r5). This campaign planned; wave 1 dispatched.
