# Worker contract, every job

You are an Opus worker in your own git worktree of `koompi/koompi-desktop`, cut from `dev`.
The main checkout is `/home/userx/workspace/koompi/koompi-desktop`. Its `.work/` is gitignored, but the lead force-adds the campaign's files, so your worktree holds a copy as old as your base; read job files and tools by the main checkout's absolute path, which is current. Repo-wide greps should exclude `.work/` and `.claude/worktrees/`.

One job per worker. The lead dispatches, verifies, merges, pushes and deploys. You do none of those.

This campaign removes things. Nothing new is built. If your diff adds more lines than it deletes, outside tests and docs, stop and say why in the report.

## Before you edit

1. Read `/home/userx/workspace/koompi/koompi-desktop/AGENTS.md`, `CONTEXT.md`, `UPSTREAM.md`, `docs/navigation.md`, `docs/conventions.md`, and `/home/userx/workspace/koompi/koompi-desktop/.claude/skills/koompi/SKILL.md`.
2. Read `docs/design/sidebars-2026-12.md` in the main checkout, all of it. It is the design; your job file is the scope. Where they disagree, stop and report.
3. Read every file you will change and everything that calls it.
4. Your worktree is cut from the main checkout's `HEAD`, which is `dev` (`worktree.baseRef: head`). Before anything else, confirm `git log --oneline -1` shows the base commit your dispatch prompt names. If it does not, stop and report both lines; do not move, reset or recreate the branch.
5. `git submodule update --init` in your worktree: `modules/common/widgets/shapes` is a submodule and the shell will not load without it.
6. Line numbers in the job files are at `1f060ace9`. If your base differs, find the code by its text, not its number.

## Rules

- Edit only the files your job owns. Need another file: stop and say which and why in the report.
- Never touch the live session: no `hyprctl` against the running Hyprland, no `qs -c koompi` IPC, no `killall`/`pkill`, no writes under `~/.config`, `~/.local`, or `/etc`. The live desktop is the founder's machine.
- A refused permission is a stop, not a routing problem. Report it and leave it.
- A step marked `(D1)` to `(D5)` depends on a founder decision in the design doc's section 10. The job file is written to the default. Your dispatch prompt says if a decision went the other way; then skip or change that step as the prompt says, and say so in the report.
- A removed thing goes whole: its files, loader, import, state readers, shortcuts, IPC target, layer rules, config keys, settings rows, docs and tests. Grep for every name you delete, in `dots/`, `sdata/`, `tests/` and `docs/` (not `docs/design/` or `docs/brainstorm/`, which are history).
- Before you delete a file as unused, prove it at your base: grep its type name and its import path across `dots/.config/quickshell/koompi`. Two files can share a type name in different directories (`classicStyle/BluetoothToggle.qml` and `modules/common/models/quickToggles/BluetoothToggle.qml`); check which one each user imports. A file the job lists that turns out to be used: leave it, and report it.
- A move is `git mv`, in a commit that changes only paths and import lines. Behaviour changes come in later commits. The shell must load after the move commit.
- Quickshell imports a directory's files and not its subdirectories. A type in `modules/koompi/aiChat/composer/` is imported as `qs.modules.koompi.aiChat.composer`; a file in the same directory needs no import.
- The `waffle` family (`modules/waffle/**`) is out of scope. It shares `GlobalStates`, `Config`, `modules/common/**` and `services/**`; if a shared thing you remove is used there, it is not unused.
- A config key users may have set that disappears follows `docs/agents/migrations.md`: say in the report whether the stale key is inert or needs a migration. The design doc's section 7 says inert for every key here; confirm it or say why not.
- Every colour, radius, font size and animation in QML binds to an `Appearance` token or role. A number of your own needs a one-line reason, and a duration from the ladder is never a timer interval (`tests/test_motion.sh`).
- QML caps: 400 lines per file, 60 per function (`tests/test_file_length.sh` enforces files). Bash and Lua caps are in `docs/conventions.md`. A file on `tests/file-length-allow.txt` may only shrink: `modules/common/Config.qml` and `hypr/hyprland/keybinds.lua` are both listed, and a row whose file moved must move with it or the test fails.
- Comments: none by default. One short lowercase line only for a non-obvious why or an external constraint. Delete stale or narrative comments in lines you touch, and any comment that names a surface you removed.
- User-facing strings go through `Translation.tr(...)` with a literal string. Do not edit `translations/*.json`. Plain, short words; a button is a verb. Name every string you add and every string whose last use you deleted.
- Shell: `set -euo pipefail`, quote every expansion, `mktemp` for temp files.
- Hyprland reads Lua here. Every dispatch, from QML (`Hyprland.dispatch`) or a script (`hyprctl dispatch`), uses the Lua form (`/usr/share/hypr/stubs/hl.meta.lua` lists them). A legacy string returns an error and does nothing, silently from QML. A bind carries a `description` prefixed with its group.
- A panel registers with `GlobalFocusGrab`, gates `WlrLayershell.keyboardFocus` on its own open flag, and is built through `LazySurface` or, like the Intelligence window, keeps its window and builds its content per open. Do not change which of those a surface does.
- Every behaviour change ships with the smallest test in `tests/` that fails without it. Prove it fails on the old code with a throwaway commit or `git diff > /home/userx/.tmp/<JOB>-handoff/fix.patch && git checkout -- <files>`, run, then `git apply` it back. A pure deletion is proved by a static test that fails while the file or name still exists.
- A test you retarget keeps what it proved. If a test opened the left sidebar only to have a panel to act on, point it at another panel and keep every assertion. Do not delete an assertion to make a test pass; if one no longer applies, say which and why.
- Never use `git stash` (push, pop or apply). The stash stack is shared with the main checkout and every worktree, and it may hold the founder's set-aside work.
- Docs that describe the behaviour you change (`docs/navigation.md`, `docs/manual/*`, `docs/agents/*`) change in the same commit, in your sections only. `docs/navigation.md` is shared by section with the other job; the BACKLOG says which sections are yours.

## Checks you run

Workers share the founder's live 8-core machine. Run the full suite and every test that starts `kwin_wayland`, `Hyprland` or `qs` through the machine-wide lock: `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh <command>` (e.g. `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`). `shellshot.sh`, `hyprshot.sh` and `measure_surfaces.sh` take the lock themselves. Waiting on it is normal; never bypass it. Each worktree holds one place in that line, and your other runs wait behind it. Hand-back: your report goes to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`. The harness refuses a worktree agent's writes into the main checkout, so do not try `.work/`; the lead copies the report there.

- The tests you touched or added, then `NO_COLOR=1 env -u HYPRLAND_INSTANCE_SIGNATURE ./tests/run.sh` once at the end (with the signature set, `test_bar_keys.sh` reads the live compositor's binds; unset it for every test you run). Baseline on `dev`: see `/home/userx/workspace/koompi/koompi-desktop/.work/BACKLOG.md`; name any failure and say whether it fails on `dev` too.
- For any QML change: run the changed surface headless and look at it:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/shellshot.sh dots/.config/quickshell/koompi /tmp/<job>-shots -- shot:before ...`
  then read the PNGs. Check `qs.log` in the out dir for `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign`, `is not a type` and `module ... is not installed`. After a deletion or a move those last two are the ones that matter.
- Surfaces that need Hyprland (anything reading `HyprlandData` or `Hyprland.focusedMonitor`, binds, layer rules, the bar's glass): the repo's own Hyprland config and shell, nested in headless KWin, isolated HOME and runtime dir:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/hyprshot.sh <your worktree root> /tmp/<job>-hypr 1920x1200 -- "ipc:sidebarRight open" sleep:1 shot:panel`
  Steps: `ipc:<target> <fn>` (qs IPC inside the nested session), `hypr:<lua dispatch>` (e.g. `hypr:hl.dsp.exec_cmd("kitty")`), `run:<cmd>`, `sleep:<s>`, `shot:<name>`. Logs: `hyprland-run.log`, `qs.qslog` (`strings` it), `run.log`.
  Both tools are safe: nothing they start can reach the live session.
  Hyprland 0.57 brings the nested output up at 1280x720 whatever size is asked (`~/.config/koompi/TODO.md`); say which size your shots really are.
  Delete only the exact paths your own runs printed, one by one. Never `rm` a glob in a shared temp location (`/tmp/*`, `~/.tmp/*`, `/tmp/hr.*`, `tmp.*`): other workers' live runs and the lead's kept evidence live there.
- Light screenshots: `theme toggleLightDark` does nothing in hyprshot's nested session. Seed a light `colors.json` as N04 did (`.work/archive/2026-11-30-island/N04-report.md`, deviation 9): `matugen ... -m light --dry-run --json hex` under a throwaway HOME, copy it into the nested HOME with a `run:` step, then `printf '\n' | tee -a <scratch copy>/shell.qml` so the shell reloads. Work on a scratch copy of the config, never on your worktree.
- Every private bus is `dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- ...` (no service directories). The stock config auto-starts the host's portals: the Hyprland one segfaults and the founder's desktop toasts a crash for each, and a private document portal on the real `XDG_RUNTIME_DIR` unmounts the live one. `tests/test_private_bus.sh` fails a test that skips it. Every headless session also gets its own `XDG_RUNTIME_DIR` (`mktemp -d`, `chmod 700`).
- Every nested Hyprland config you write sets `ecosystem = { no_update_news = true, no_donation_nag = true }`. `tests/test_nested_hyprland_quiet.sh` fails a test that skips it. Never run a probe you expect to crash an app; if one must, say so in the report. Close what you started before a nested session ends; `hyprshot.sh` closes its own steps' windows. A stand-in for `pidof` or `pgrep` fakes only the names it must and hands every other name to the real tool.
- No GUI process (`qml`, `qml6`, `qs`, an app, a dialog) ever runs with the founder's real `HOME`, `XDG_RUNTIME_DIR` (`/run/user/1000`) or `WAYLAND_DISPLAY`: its window lands on their screen and its crash toasts their desktop. Render with `shellshot.sh`/`hyprshot.sh`, or `QT_QPA_PLATFORM=offscreen` with `env -u WAYLAND_DISPLAY -u DISPLAY` and a `mktemp -d` HOME and runtime dir.
- Nothing in a test may reach a model or the network. A test of the chat drives the composer and the command table, and never sends a question to an endpoint; shim the fetch if a path could.
- `tests/run.sh` stops what a test leaves running and stops when the machine sleeps. Do not leave your own orphans: a test you add cleans up its compositor, bus and fixtures in a `trap`.
- `qmlformat` exit codes and `qmllint` prove nothing on this tree (see the gotchas in AGENTS.md's vault); do not cite them.
- Look at every screenshot you take, in full, in dark and in light. Check a Khmer string in each label you change for wrapping and clipping. Say what you saw, not that it rendered.

## Landing

- Atomic commits on your worktree branch; the message says why, in the repo's style (`git log --oneline -15`). Never add a co-author trailer or "Generated with" line. Never `--no-verify`. Do not push, merge or deploy.
- Write your report to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md` (not `.work/`; see above): what changed and why (file:line); every file you deleted, with `git diff --stat <base>..HEAD | tail -1` and the acceptance grep that shows no reference is left; every file you moved; the test that fails without the change and its before/after output; the full-suite tail; the screenshots you looked at and what you saw; `Translation.tr` strings added and orphaned; each `(D)` step you did or skipped; anything you could not do and the exact reason.
- Your "done" is a claim. The lead re-runs every check.
