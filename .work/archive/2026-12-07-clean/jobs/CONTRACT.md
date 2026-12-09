# Worker contract, clean inside and out (wave 1)

You are an Opus worker in your own git worktree of `koompi/koompi-desktop`, cut from `dev`. The main checkout is `/home/userx/workspace/koompi/koompi-desktop`; read `.work/` files by that absolute path. Repo-wide greps exclude `.work/` and `.claude/worktrees/`.

One job per worker. The lead dispatches, verifies, merges, pushes and deploys. You do none of those.

The campaign: the founder asked for a desktop that is "clean both the users' facing and the part that users don't see ... beautiful both inside and outside". Five auditors found what is unused; the founder approved wave 1 of `/home/userx/workspace/koompi/koompi-desktop/.work/AUDIT.md` (Part 1, bugs; Part 2, dead code). Your job file names your IDs. The evidence for each ID is in the auditors' hand-backs, `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/<letter>.md`. An auditor's evidence is a claim, and so is the lead's re-check.

## Before you edit

1. Read `/home/userx/workspace/koompi/koompi-desktop/AGENTS.md`, `CONTEXT.md`, `UPSTREAM.md`, `docs/conventions.md`, `docs/agents/migrations.md`, and `/home/userx/workspace/koompi/koompi-desktop/.claude/skills/koompi/SKILL.md`.
2. Read `.work/AUDIT.md` whole, then your job file, then every hand-back section your IDs point to.
3. Confirm `git log --oneline -1` shows the base commit your dispatch prompt names. If not, stop and report both lines; do not move, reset or recreate the branch.
4. `git submodule update --init` (the shell will not load without `modules/common/widgets/shapes`). If that fails, copy the contents of the main checkout's `dots/.config/quickshell/koompi/modules/common/widgets/shapes/` into yours and delete the copied `shapes/.git`; never commit the copy.

## How to delete

- **Prove it again, in your worktree, before you delete it.** For each path, type, key, function, unit, package entry or bind: grep its name and the distinctive part of its name across the whole tree (QML basenames, singletons, string paths, `Loader { source }`, `Qt.resolvedUrl`, IPC targets called from Lua, scripts, `.desktop` and systemd files, setup steps, PKGBUILD lists, `config.json` defaults, migrations, tests, docs). Quote each command and what it found in your report. If anything live reaches it, do not delete it: report it.
- **Only your IDs.** Anything in `.work/AUDIT.md` Part 3 stays as it is, even where it looks dead; your job file lists the near misses. Something dead you find that is not on your list goes in your report, not in your diff.
- **What goes with it goes with it:** tests that test only the deleted thing, the parts of a test that do, docs lines that describe only it, translation rows (shell job only), PKGBUILD and setup lines, `matugen/config.toml` entries, `file-length-allow.txt` rows. A test that also proves something live keeps that part; say which assertion you removed and why it no longer applies.
- **Existing users.** For each thing that lives on a user's machine after an update (an installed file under `~/.config` or `~/.local`, a unit, a package, a config key in `~/.config/koompi/config.json`), say what an existing user is left with. Where that would be a leftover that misbehaves or a broken setup, add the repair the koompi skill names (a migration per `docs/agents/migrations.md`, or an `arch_drop_deprecated` entry), with a test. Where it is only an inert file, say so and leave it.
- **A fix** (Part 1) ships with the smallest test in `tests/` that fails without it. Prove it fails on the old code (`git diff > /home/userx/.tmp/<JOB>-handoff/fix.patch && git checkout -- <files>`, run, `git apply` it back).
- Comments: none by default; one short lowercase line for a non-obvious why. Delete comments that lie in lines you touch.
- QML caps 400 lines per file and 60 per function; JS and Lua 300 and 50. User-facing strings go through `Translation.tr(...)` with a literal string. Name every string you add, change or orphan.

## Ownership

Each job owns the paths its file names. Lines that only name something you delete may be removed from any file (a doc row, a setup line, a PKGBUILD entry); say which in your report, because another job may hold that file and the lead merges both. Anything more in a file you do not own: stop and write the exact edit in your report.

`translations/*.json` belong to the shell job alone. Other jobs never edit them; they name the strings.

## Never

- Touch the live session: no `hyprctl` against the running Hyprland, no `qs -c koompi` IPC, no `killall`/`pkill`, no `systemctl` changes, no writes under `~/.config`, `~/.local`, `/run/user/1000`, `/etc` or `/usr`. No `sudo`, no `pacman -S/-R/-U`. Read-only queries are fine (`pacman -Q`, `systemctl --user list-unit-files`, `hyprctl -j` reads).
- Run a GUI process (`qs`, `qml`, an app) with the founder's `HOME`, `XDG_RUNTIME_DIR` or `WAYLAND_DISPLAY`. Use `shellshot.sh`/`hyprshot.sh` or `QT_QPA_PLATFORM=offscreen` with `env -u WAYLAND_DISPLAY -u DISPLAY` and a `mktemp -d` HOME and runtime dir.
- `git stash` in any form; `git push`, `merge`, `rebase` onto another branch, `reset --hard` of anything but your own uncommitted work.
- Reach the network, except where your job file allows one named download.
- Route around a refused permission. A refusal is a stop: report it and leave it.
- `rm` a glob in a shared temp location. Delete only the exact paths your own runs printed.

## Checks you run

Workers share the founder's live 8-core machine. Everything heavy goes through the machine-wide lock, `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh <command>`: every test that starts `kwin_wayland`, `Hyprland` or `qs`, every `cargo build`/`cargo test`/`cargo clippy`, every `zig build`. Waiting on the lock is normal; never bypass it.

- Unset the signature for every test: `env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/<test>.sh`.
- Run every test that names a file you touched (`grep -l <path or name> tests/*.sh`), every test you changed or added, and these static ones: `test_file_length.sh`, `test_translation_keys.sh`, `test_private_bus.sh`, `test_nested_hyprland_quiet.sh`.
- **Do not run the full suite.** The lead runs it once on the merge of all four jobs. Baseline: `.work/BACKLOG.md`.
- For a QML change: render the changed surface headless (`.work/tools/shellshot.sh dots/.config/quickshell/koompi /home/userx/.tmp/<JOB>-handoff/shots -- shot:before ...`) or nested (`.work/tools/hyprshot.sh <worktree> /home/userx/.tmp/<JOB>-handoff/hypr 1920x1200 -- "ipc:island open" sleep:1 shot:island`), read every PNG in full, and check the log for `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign`, `is not a type`, `module ... is not installed`, `is not defined`. Deleting a QML file that something still loads shows up there and nowhere else.
- `qmlformat` and `qmllint` prove nothing on this tree; do not cite them.
- Every private bus is `dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- ...`; every nested Hyprland config sets `ecosystem = { no_update_news = true, no_donation_nag = true }`; a test you add cleans up in a `trap`.

## Landing

- Atomic commits on your worktree branch, one per ID or per close group, each message saying what went and why, in the repo's style (`git log --oneline -15`). Never a co-author trailer or "Generated with" line. Never `--no-verify`.
- **Your report is your final message.** The harness refuses report files from subagents; do not try another route. Evidence files (logs, shots, patches) may go under `/home/userx/.tmp/<JOB>-handoff/`.
- The report: per ID, what went or what was fixed (path, or file:line), the grep that proved it unused and its result, what went with it, what an existing user is left with; `git diff --stat <base>..HEAD | tail -1`; each test you ran, with its last lines; for each fix, the test's output before and after; strings added, changed and orphaned; the near misses you left and why; anything you could not do and the exact reason.
- Your "done" is a claim. The lead re-runs every check.
