# Worker contract, every job

You are an Opus worker in your own git worktree of `koompi/koompi-desktop`, cut from `dev`.
The main checkout is `/home/userx/workspace/koompi/koompi-desktop`. Its `.work/` is gitignored, but the lead force-adds the campaign's files, so your worktree holds a copy as old as your base; read job files and tools by the main checkout's absolute path, which is current. Repo-wide greps should exclude `.work/` and `.claude/worktrees/`.

One job per worker. The lead dispatches, verifies, merges, pushes and deploys. You do none of those.

## Before you edit

1. Read `/home/userx/workspace/koompi/koompi-desktop/AGENTS.md`, `CONTEXT.md`, `UPSTREAM.md`, `docs/navigation.md`, `docs/conventions.md`, and `/home/userx/workspace/koompi/koompi-desktop/.claude/skills/koompi/SKILL.md`.
2. Read `docs/design/island-2026-11.md` in the main checkout: all of sections 3, 4.9 and 4.10, and the sections your job cites. It is the design; your job file is the scope. Where they disagree, stop and report.
3. Read every file you will change and everything that calls it.
4. Your worktree is cut from the main checkout's `HEAD`, which is `dev` (`worktree.baseRef: head`). Before anything else, confirm `git log --oneline -1` shows the base commit your dispatch prompt names. If it does not, stop and report both lines; do not move, reset or recreate the branch.
5. `git submodule update --init` in your worktree: `modules/common/widgets/shapes` is a submodule and the shell will not load without it.
6. A Rust job also reads `shell-services/shelld/PROTOCOL.md`, `shell-services/Cargo.toml` and the crate it builds on.

## Rules

- Edit only the files your job owns. Need another file: stop and say which and why in the report.
- Never touch the live session: no `hyprctl` against the running Hyprland, no `qs -c koompi` IPC, no `killall`/`pkill`, no writes under `~/.config`, `~/.local`, or `/etc`. The live desktop is the founder's machine.
- A refused permission is a stop, not a routing problem. Report it and leave it.
- Nusa is a reference for behaviour and layout only. Do not copy its code, images, icon, text or assets, and do not open its site sources to lift values. Colours, radii, sizes, type and durations come from `Appearance` and from section 4.5 and 4.6 of the design doc.
- Every colour, radius, font size and animation in QML binds to an `Appearance` token or role. A number of your own needs a one-line reason, and a duration from the ladder is never a timer interval (`tests/test_motion.sh`).
- QML caps: 400 lines per file, 60 per function (`tests/test_file_length.sh` enforces files). Rust: 600 and 80. Bash and Lua caps are in `docs/conventions.md`. A file on `tests/file-length-allow.txt` may only shrink: `modules/common/Config.qml` (827) and `hypr/hyprland/keybinds.lua` (438) are both at their row, and `modules/common/Appearance.qml` is 3 lines under 400.
- Comments: none by default. One short lowercase line only for a non-obvious why or an external constraint. Delete stale or narrative comments in lines you touch.
- User-facing strings go through `Translation.tr(...)` with a literal string. Do not edit `translations/*.json`. Plain, short words; a button is a verb.
- Shell: `set -euo pipefail`, quote every expansion, `mktemp` for temp files.
- Hyprland reads Lua here. Every dispatch, from QML (`Hyprland.dispatch`) or a script (`hyprctl dispatch`), uses the Lua form: `hl.dsp.exec_cmd(cmd, { float = true, ... })`, `hl.dsp.focus({ window = "address:0x..." })`, and so on (`/usr/share/hypr/stubs/hl.meta.lua` lists them). A legacy string like `exec [float] kitty` or `focuswindow address:...` returns an error and does nothing, silently from QML. Prove a dispatch works in the nested harness, never by its exit code alone.
- A new panel registers with `GlobalFocusGrab`, gates `WlrLayershell.keyboardFocus` on its own open flag as `flag ? OnDemand : None`, and is built through `LazySurface`. A bind carries a `description` prefixed with its group.
- Nothing reaches the network without the consent the design doc's section 8 names. A test that could fetch must shim the fetch.
- Backend logic that parses or keeps state is Rust in `shell-services`, served by `koompi-shelld`. No new Python or bash backend. Pure UI state stays QML.
- Workspace dependencies are declared once in `shell-services/Cargo.toml`. You may not edit that file or add a crate. Missing something: stop and report it. `Cargo.lock` is the lead's too; if your build changes it, say so.
- A removed surface goes whole, in the job that replaces it: its files, loader, state flag, shortcuts, IPC target, layer rules, config keys, settings rows, docs and tests. Grep for every name you delete. A config key users may have set that disappears follows `docs/agents/migrations.md`: say in the report whether the stale key is inert or needs a migration, and write the migration when it does.
- Every behaviour change ships with the smallest test in `tests/` that fails without it. Prove it fails on the old code with a throwaway commit or `git diff > /home/userx/.tmp/<JOB>-handoff/fix.patch && git checkout -- <files>`, run, then `git apply` it back.
- Never use `git stash` (push, pop or apply). The stash stack is shared with the main checkout and every worktree, and it holds the founder's set-aside work.
- Docs that describe the behaviour you change (`docs/navigation.md`, `docs/manual/*`, `docs/agents/*`) change in the same commit.

## Checks you run

Workers share the founder's live 8-core machine. Run the full suite, every `cargo build` or `cargo test`, and every test that starts `kwin_wayland`, `Hyprland` or `qs` through the machine-wide lock: `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh <command>` (e.g. `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`). `shellshot.sh`, `hyprshot.sh` and `measure_surfaces.sh` take the lock themselves. Waiting on it is normal; never bypass it. Each worktree holds one place in that line, and your other runs wait behind it. Hand-back: your report goes to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`. The harness refuses a worktree agent's writes into the main checkout, so do not try `.work/`; the lead copies the report there.

- The tests you touched or added, then `NO_COLOR=1 env -u HYPRLAND_INSTANCE_SIGNATURE ./tests/run.sh` once at the end (with the signature set, `test_bar_keys.sh` reads the live compositor's binds; unset it for every test you run). Baseline on `dev`: see `/home/userx/workspace/koompi/koompi-desktop/.work/BACKLOG.md`; name any failure and say whether it fails on `dev` too.
- A Rust job: `cargo test -p <your crates>` and `cargo build --release --locked -p koompi-shelld` in `shell-services`, with a `--target-dir` inside your worktree, plus `tests/test_shell_services.sh` and `shell-services/shelld/tests/test_shelld.py`. Its D-Bus fixtures run on a private bus, as below.
- For any QML change: run the changed surface headless and look at it:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/shellshot.sh dots/.config/quickshell/koompi /tmp/<job>-shots -- shot:before ...`
  then read the PNGs. Check `qs.log` in the out dir for `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign`.
- Surfaces that need Hyprland (anything reading `HyprlandData` or `Hyprland.focusedMonitor`, binds, layer rules, the bar's glass): the repo's own Hyprland config and shell, nested in headless KWin, isolated HOME and runtime dir:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/hyprshot.sh <your worktree root> /tmp/<job>-hypr 1920x1200 -- "ipc:island open" sleep:1 shot:island`
  Steps: `ipc:<target> <fn>` (qs IPC inside the nested session), `hypr:<lua dispatch>` (e.g. `hypr:hl.dsp.exec_cmd("kitty")`), `run:<cmd>`, `sleep:<s>`, `shot:<name>`. Logs: `hyprland-run.log`, `qs.qslog` (`strings` it), `run.log`.
  Both tools are safe: nothing they start can reach the live session.
  Hyprland 0.57 brings the nested output up at 1280x720 whatever size is asked (`~/.config/koompi/TODO.md`); say which size your shots really are.
  Delete only the exact paths your own runs printed, one by one. Never `rm` a glob in a shared temp location (`/tmp/*`, `~/.tmp/*`, `/tmp/hr.*`, `tmp.*`): other workers' live runs and the lead's kept evidence live there, and two workers have already wiped them that way.
- Every private bus is `dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- ...` (no service directories). The stock config auto-starts the host's portals: the Hyprland one segfaults and the founder's desktop toasts a crash for each, and a private document portal on the real `XDG_RUNTIME_DIR` unmounts the live one. `tests/test_private_bus.sh` fails a test that skips it. Every headless session also gets its own `XDG_RUNTIME_DIR` (`mktemp -d`, `chmod 700`).
- Every nested Hyprland config you write sets `ecosystem = { no_update_news = true, no_donation_nag = true }`. A second Hyprland start in one data home (a retried session) runs `hyprland-update-screen`, which segfaults there, and every coredump under uid 1000 is a crash toast on the founder's desktop. `tests/test_nested_hyprland_quiet.sh` fails a test that skips it. Never run a probe you expect to crash an app; if one must, say so in the report. An app still open when a nested compositor exits can crash too (Dolphin did, six times): close what you started before the session ends; `hyprshot.sh` closes its own steps' windows. A stand-in for `pidof` or `pgrep` fakes only the names it must and hands every other name to the real tool: a nested shell that thinks easyeffects or hyprsunset is not running starts its own, and each one aborts (J44 caused 8 toasts that way).
- No GUI process (`qml`, `qml6`, `qs`, an app, a dialog) ever runs with the founder's real `HOME`, `XDG_RUNTIME_DIR` (`/run/user/1000`) or `WAYLAND_DISPLAY`: its window lands on their screen and its crash toasts their desktop. Render with `shellshot.sh`/`hyprshot.sh`, or `QT_QPA_PLATFORM=offscreen` with `env -u WAYLAND_DISPLAY -u DISPLAY` and a `mktemp -d` HOME and runtime dir.
- `tests/run.sh` stops what a test leaves running and stops when the machine sleeps. Do not leave your own orphans: a test you add cleans up its compositor, bus and fixtures in a `trap`.
- `qmlformat` exit codes and `qmllint` prove nothing on this tree (see the gotchas in AGENTS.md's vault); do not cite them.
- Look at every screenshot you take, in full, in dark and in light. Check a Khmer string in each label you add for wrapping and clipping. Say what you saw, not that it rendered.

## Landing

- Atomic commits on your worktree branch; the message says why, in the repo's style (`git log --oneline -15`). Never add a co-author trailer or "Generated with" line. Never `--no-verify`. Do not push, merge or deploy.
- Write your report to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md` (not `.work/`; see above): what changed and why (file:line), everything you deleted and the grep that shows no reference is left, the test that fails without the change and its before/after output, the full-suite tail, the screenshots you looked at and what you saw, new `Translation.tr` strings, anything you could not do and the exact reason.
- Your "done" is a claim. The lead re-runs every check.

## The island as N01 built it (landed on `dev` as `1c6c673cf`; read before any QML job)

These are facts in the tree, and they override any job file that says otherwise.

- **Page files.** A page's root is `modules/koompi/island/pages/<Id>Page.qml` (`MediaPage.qml`, `DayPage.qml`, `TimerPage.qml`, `AskPage.qml`). Quickshell imports a directory's files and not its subdirectories, so the root sits in `pages/` and its parts go in `pages/<id>/` (import them as `qs.modules.koompi.island.pages.<id>`). The registry `IslandPages.qml` already lists all four ids; a missing file is skipped, so adding the file is enough. Do not edit the registry.
- **Page interface** (`IslandPageStack.qml`): the page sets its implicit size; it may declare `maxWidth` and `maxHeight` (bound for it), `available` (false hides it from the row and the keys), `initialFocusItem` (focused when the island is held), and functions `opened(arg)` and `closed()`.
- **IPC target `island`:** `toggle`, `open`, `close`, `page <id>`, `pageWith <id> <arg>` (Quickshell's IPC has no optional arguments), `peek <icon> <text> <progress 0-100, below 0 for none> <ms, 0 for osd.timeout>`; readable `state` (`rest`, `peek`, `open`), `current` (the page shown, empty when shut) and `built`. So a test writes `qs ipc call island pageWith day calendar`, and reads `qs ipc prop get island current`.
- **From outside the island** (a bar widget, a service): `GlobalStates.islandPageRequested(page, screen)` (screen null means the focused one) and `GlobalStates.islandPeekRequested(spec)`. Nothing outside the island holds a handle on it.
- **A peek spec** is `{ id, icon, text, progress, duration }`, `progress` 0 to 1 or -1 for no bar, `duration` ms or 0 for `Config.options.osd.timeout`. `Island.peek` ignores a peek while the island is open or not allowed.
- **Peek sources** live inside `peek/PeekHost.qml`, a `Scope` built with the island's Scope (it has `island`, `show(spec)`, `cancel()`, `active`, `spec`). A source calls `root.island.peek(spec)` so the open-island rule holds.
