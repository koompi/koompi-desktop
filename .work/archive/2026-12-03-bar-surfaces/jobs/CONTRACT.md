# Worker contract, every job

You are an Opus worker in your own git worktree of `koompi/koompi-desktop`, cut from `dev` (job C: a worktree of `~/workspace/kiri`; the section "Job C" at the end replaces what does not apply).
The main checkout is `/home/userx/workspace/koompi/koompi-desktop`. Its `.work/` is gitignored, but the lead force-adds the campaign's files, so your worktree holds a copy as old as your base; read job files and tools by the main checkout's absolute path, which is current. Repo-wide greps should exclude `.work/` and `.claude/worktrees/`.

One job per worker. The lead dispatches, verifies, merges, pushes and deploys. You do none of those.

## Before you edit

1. Read `/home/userx/workspace/koompi/koompi-desktop/AGENTS.md`, `CONTEXT.md`, `UPSTREAM.md`, `docs/navigation.md`, `docs/conventions.md`, and `/home/userx/workspace/koompi/koompi-desktop/.claude/skills/koompi/SKILL.md`.
2. Read `docs/design/bar-surfaces-2026-12.md` in the main checkout, all of it. It is the design; your job file is the scope. Where they disagree, stop and report.
3. Read every file you will change and everything that calls it.
4. Your worktree is cut from the main checkout's `HEAD`, which is `dev` (`worktree.baseRef: head`). Before anything else, confirm `git log --oneline -1` shows the base commit your dispatch prompt names. If it does not, stop and report both lines; do not move, reset or recreate the branch.
5. `git submodule update --init` in your worktree: `modules/common/widgets/shapes` is a submodule and the shell will not load without it.
6. Line numbers in the job files are at `a47974515`. If your base differs, find the code by its text, not its number.

## Rules

- Edit only the files your job owns. Need another file: stop and say which and why in the report.
- Nine files hold the founder's uncommitted work and belong to no job, whatever folder they sit in: `docs/manual/03-desks.md`, `docs/navigation.md`, `dots/.config/hypr/hyprland/lib/init.lua`, `dots/.config/hypr/hyprland/variables.lua`, `modules/koompi/bar/WindowActionsMenu.qml`, `modules/koompi/bar/Workspaces.qml`, `modules/settings/BarConfig.qml`, `modules/waffle/taskView/TaskViewContent.qml`, `tests/test_desk_walk_bounded.sh`. If your change needs one of them touched, write the exact edit in your report for the lead.
- Never touch the live session: no `hyprctl` against the running Hyprland, no `qs -c koompi` IPC, no `killall`/`pkill`, no writes under `~/.config`, `~/.local`, `/run/user/1000` or `/etc`. The live desktop is the founder's machine.
- A refused permission is a stop, not a routing problem. Report it and leave it.
- Never sign in to ChatGPT, and never send a request to OpenAI or any model endpoint. Sign-in, tokens, the model list and answers come from the `KOOMPI_CHATGPT_AUTH` stand-in helper, the `KOOMPI_CHATGPT_*` overrides and recorded responses served from `127.0.0.1`. The real sign-in is the founder's, live, after deploy. Do not read `chatgpt_auth.py`'s real credentials file or the keyring. This machine's own model server on 127.0.0.1:9379, which `tests/test_ai_e2e.sh` asks, is not a model endpoint in this sense: run the suite whole.
- What OpenAI's API returns is known only from its public pages and from `scripts/ai/chatgpt_auth.py`. In your report, mark each field or behaviour you built on as confirmed (name the page or the line) or a guess.
- Every colour, radius, font size and animation in QML binds to an `Appearance` token or role, or to the bar's scheme. A number of your own needs a one-line reason, and a duration from the ladder is never a timer interval (`tests/test_motion.sh`).
- QML caps: 400 lines per file, 60 per function (`tests/test_file_length.sh` enforces files). JavaScript and Lua: 300 and 50. A file on `tests/file-length-allow.txt` may only shrink: `modules/common/Config.qml` (775 of 827), `services/ai/ModelRegistry.qml` (399 of 403), `services/ai/ToolRunner.qml`, `services/ai/Conversation.qml` and `aiChat/AiMessage.qml` are listed. `services/ai/Requester.qml` (393) and `services/Ai.qml` (389) are near the cap. New behaviour goes in a new file, not into one of these.
- Comments: none by default. One short lowercase line only for a non-obvious why or an external constraint. Delete stale or narrative comments in lines you touch.
- User-facing strings go through `Translation.tr(...)` with a literal string. Do not edit `translations/*.json`. Plain, short words; a button is a verb. Name every string you add and every string whose last use you deleted.
- A config key you add follows `docs/agents/migrations.md`: say in the report what an existing user gets with no migration.
- Shell: `set -euo pipefail`, quote every expansion, `mktemp` for temp files.
- Hyprland reads Lua here. Every dispatch, from QML (`Hyprland.dispatch`) or a script (`hyprctl dispatch`), uses the Lua form (`/usr/share/hypr/stubs/hl.meta.lua` lists them). A legacy string returns an error and does nothing, silently from QML.
- A panel registers with `GlobalFocusGrab`, gates `WlrLayershell.keyboardFocus` on its own open flag, and is built through `LazySurface` or keeps its window and builds its content per open. Do not change which of those a surface does.
- Quickshell imports a directory's files and not its subdirectories.
- The `waffle` family (`modules/waffle/**`) is out of scope. It shares `GlobalStates`, `Config`, `modules/common/**` and `services/**`; a shared thing you change must behave the same there.
- Every behaviour change ships with the smallest test in `tests/` that fails without it. Prove it fails on the old code with a throwaway commit or `git diff > /home/userx/.tmp/<JOB>-handoff/fix.patch && git checkout -- <files>`, run, then `git apply` it back.
- A test you retarget keeps what it proved. Do not delete an assertion to make a test pass; if one no longer applies, say which and why.
- Never use `git stash` (push, pop or apply). The stash stack is shared with the main checkout and every worktree, and it may hold the founder's set-aside work.
- Docs that describe the behaviour you change (`docs/manual/*`, `docs/agents/*`) change in the same commit, in the files your job owns. `docs/navigation.md` is not yours: put the paragraph you would add in your report.

## Motion (design doc, section 8)

The founder: "make sure the animation must be smooth when switching". If your job changes anything that switches (a colour set, a surface, a shape, a label), it meets these, and your report shows how:

- A switch runs on an `Appearance.animation` role, never a number of your own: `elementMoveFast` for a colour or a fade, the role the neighbours use for a move or a resize. 200 ms or less. With `appearance.reduceMotion` on, a colour or fade takes 100 ms or less and a move takes none.
- Things that change together share one progress. Drive them from one animated value; do not give each its own `Behavior`. A reader of the bar's scheme adds no `Behavior` on a scheme colour: the scheme already fades, and a second ease lags behind it.
- A translucent surface's alpha stays at or above its layer's `ignore_alpha` (0.2 for the bar, its menus, the island and `kiri-voice`) through the whole fade, so it never flashes clear.
- Proof one, the test: in the real component, trigger the switch, sample the animated values every frame (`FrameAnimation`, as `tests/test_motion.sh` times a surface), and assert: every value starts moving on the same frame and lands on the same frame; the landing is inside the budget; both Reduce Motion cases; the alpha floor. Show it failing on the old code.
- Proof two, the frames: in the nested harness, a sequence across the switch (`shot:f0 sleep:0.05 shot:f1 ...`), each PNG read in full. Say what you saw at the start, in the middle and at the end, and the real spacing between frames (from the files' timestamps). If the harness cannot take frames closer than the fade is long, say so; the test then carries the timing and the frames carry "no jump before, no leftover after".

## Checks you run

Workers share the founder's live 8-core machine. Run the full suite and every test that starts `kwin_wayland`, `Hyprland` or `qs` through the machine-wide lock: `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh <command>` (e.g. `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`). `shellshot.sh`, `hyprshot.sh` and `measure_surfaces.sh` take the lock themselves. Waiting on it is normal; never bypass it. Each worktree holds one place in that line, and your other runs wait behind it. Hand-back: your report goes to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`. The harness refuses a worktree agent's writes into the main checkout, so do not try `.work/`; the lead copies the report there.

- The tests you touched or added, then `NO_COLOR=1 env -u HYPRLAND_INSTANCE_SIGNATURE ./tests/run.sh` once at the end (with the signature set, `test_bar_keys.sh` reads the live compositor's binds; unset it for every test you run). Baseline on `dev`: see `/home/userx/workspace/koompi/koompi-desktop/.work/BACKLOG.md`; name any failure and say whether it fails on `dev` too.
- For any QML change: run the changed surface headless and look at it:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/shellshot.sh dots/.config/quickshell/koompi /tmp/<job>-shots -- shot:before ...`
  then read the PNGs. Check `qs.log` in the out dir for `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign`, `is not a type` and `module ... is not installed`.
- Surfaces that need Hyprland (the bar's glass, layer rules, blur, the island over a window, anything reading `HyprlandData`): the repo's own Hyprland config and shell, nested in headless KWin, isolated HOME and runtime dir:
  `/home/userx/workspace/koompi/koompi-desktop/.work/tools/hyprshot.sh <your worktree root> /tmp/<job>-hypr 1920x1200 -- "ipc:island open" sleep:1 shot:island`
  Steps: `ipc:<target> <fn>` (qs IPC inside the nested session), `hypr:<lua dispatch>` (e.g. `hypr:hl.dsp.exec_cmd("kitty")`), `run:<cmd>`, `sleep:<s>`, `shot:<name>`. Logs: `hyprland-run.log`, `qs.qslog` (`strings` it), `run.log`.
  Both tools are safe: nothing they start can reach the live session.
  Hyprland 0.57 brings the nested output up at 1280x720 whatever size is asked (`~/.config/koompi/TODO.md`); say which size your shots really are.
  Delete only the exact paths your own runs printed, one by one. Never `rm` a glob in a shared temp location (`/tmp/*`, `~/.tmp/*`, `/tmp/hr.*`, `tmp.*`): other workers' live runs and the lead's kept evidence live there.
- A glass bar needs a wallpaper the shell has measured. Seed one with a `run:` step into the nested HOME (a bright one and a dark one, generated with `magick`, never the founder's files), and wait for `BarTone` before the first shot. A flipped glass bar is a bright wallpaper in dark mode. A solid bar is the same session with a window against the bar.
- Light screenshots: `theme toggleLightDark` does nothing in hyprshot's nested session. Seed a light `colors.json` as N04 did (`.work/archive/2026-11-30-island/N04-report.md`, deviation 9): `matugen ... -m light --dry-run --json hex` under a throwaway HOME, copy it into the nested HOME with a `run:` step, then `printf '\n' | tee -a <scratch copy>/shell.qml` so the shell reloads. Work on a scratch copy of the config, never on your worktree.
- Every private bus is `dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- ...` (no service directories). `tests/test_private_bus.sh` fails a test that skips it. Every headless session also gets its own `XDG_RUNTIME_DIR` (`mktemp -d`, `chmod 700`); the bar's runtime file is written there and nowhere else.
- Every nested Hyprland config you write sets `ecosystem = { no_update_news = true, no_donation_nag = true }`. `tests/test_nested_hyprland_quiet.sh` fails a test that skips it. Never run a probe you expect to crash an app; if one must, say so in the report. Close what you started before a nested session ends. A stand-in for `pidof` or `pgrep` fakes only the names it must and hands every other name to the real tool.
- No GUI process (`qml`, `qml6`, `qs`, `kiri`, an app, a dialog) ever runs with the founder's real `HOME`, `XDG_RUNTIME_DIR` (`/run/user/1000`) or `WAYLAND_DISPLAY`: its window lands on their screen and its crash toasts their desktop. Render with `shellshot.sh`/`hyprshot.sh`, or `QT_QPA_PLATFORM=offscreen` with `env -u WAYLAND_DISPLAY -u DISPLAY` and a `mktemp -d` HOME and runtime dir.
- Nothing in a test may reach a model or the network. Shim the fetch if a path could, and assert in the test that nothing but `127.0.0.1` was asked.
- `tests/run.sh` stops what a test leaves running and stops when the machine sleeps. Do not leave your own orphans: a test you add cleans up its compositor, bus and fixtures in a `trap`.
- `qmlformat` exit codes and `qmllint` prove nothing on this tree; do not cite them.
- Look at every screenshot you take, in full, in dark and in light. Check a Khmer string in each label you change for wrapping and clipping. Say what you saw, not that it rendered.

## Landing

- Atomic commits on your worktree branch; the message says why, in the repo's style (`git log --oneline -15`). Never add a co-author trailer or "Generated with" line. Never `--no-verify`. Do not push, merge or deploy.
- Write your report to `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md` (not `.work/`; see above): what changed and why (file:line); `git diff --stat <base>..HEAD | tail -1`; proof that none of the founder's nine files is in your diff (`git diff --name-only <base>..HEAD`); the test that fails without the change and its before/after output; the motion proofs, both; the full-suite tail; the screenshots you looked at and what you saw; `Translation.tr` strings added and orphaned; each confirmed-or-guess line for anything of OpenAI's; the paragraph you would add to `docs/navigation.md`; anything you could not do and the exact reason.
- Your "done" is a claim. The lead re-runs every check.

## Job C (Kiri)

- Your worktree is of `/home/userx/workspace/kiri`, cut from the commit your dispatch prompt names, which contains the founder's pill work. Read Kiri's `CLAUDE.md` first; its rules stand where they differ from the QML and bash rules above.
- You change nothing in `koompi/koompi-desktop`. The shell's half (the runtime file, the layer rule) is job A's and has landed; read `docs/design/bar-surfaces-2026-12.md` section 3.4 for the file's shape and `docs/agents/theming.md` for what A built.
- Checks: `cargo test`, `cargo clippy` with no new warnings, `cargo build --release`. Heavy builds go through `heavy.sh`.
- To see the pill: start the nested shell with `hyprshot.sh` from the main checkout and run your built binary inside it with a `run:` step, so it gets the nested `WAYLAND_DISPLAY`, HOME and runtime dir. Do not load a speech model or open a microphone for a colour check: use or add a flag or an environment override that shows the pill in a fixed state, and say what you added.
- Never run Kiri against the founder's session, and never send it `SIGUSR1`/`SIGUSR2` outside your nested session: a real dictation may be running.
