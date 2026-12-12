# E1. Going back from a bad update (roadmap item 7)

Rules: `jobs/CONTRACT.md`. Plan: `docs/roadmap.md` item 7 and `docs/design/self-healing-2026-12.md` H2.

## The fault

An update that breaks the desktop leaves a broken desktop. This machine's root is ext4, so there is no snapper and no system snapshot to go back to. On the git route the cause of a broken desktop is almost always in `dots/`: a Hyprland config error, or a shell that does not come up.

## What to build

1. **Last good commit.** At the end of a `koompi update` whose post-check passed, write the installed commit to `~/.local/state/koompi/last-good-commit`. When the tree was dirty (`update_pull` installs "from the tree as it stands"), the installed files match no commit: record nothing new and keep the old value.
2. **Before `install_files`**, save copies of `~/.config/koompi/config.json` and `~/.local/state/koompi/config-defaults.json`. The defaults migration rewrites them after `install_files`, outside `backup_existing`.
3. **Post-check**, after `reload_session`:
   - Hyprland has no config errors. `hyprctl configerrors -j` prints `[""]` when there are none (checked by the lead on Hyprland 0.57).
   - The shell answers its IPC within a bounded wait. Pick a cheap call that exists and say which one.
   - Skip the check, and record nothing, when there is no Hyprland session, when the session is locked (`session_locked` in `sdata/lib/common.sh`), or when `KOOMPI_SETUP_NO_RELOAD` is set.
   - Do not use `koompi doctor`: it fails for unrelated reasons and would cause false go-backs.
4. **Go back on a failed check, automatically.** A dead shell cannot draw a question.
   - Reinstall the desktop's files from the last good commit. Do not restore from `backups/`: `backup_existing` walks the new tree only, so files that `rsync --delete` removed are never backed up.
   - Put the files in place with a detached `git worktree` of that commit in a temp dir, with the shapes submodule, through the same `install_files`. Remove the worktree afterwards: `git worktree list` must be as it was. Never call `record_repo_path` from it.
   - Put the saved `config.json` and `config-defaults.json` back, then `reload_session`.
   - Hold the bad commit in `~/.local/state/koompi/held-commit`. While HEAD equals it, `koompi update` does not install files from it and says why in one line. The hold ends when HEAD moves. No hold on a dirty tree.
   - Show one notice in plain words saying the update did not start cleanly and the desktop went back to the version before. The text is the lead's to check against the design rules.
   - With no last good commit recorded, do not guess: say so and leave things as they are.
5. **`koompi update --back`** does the same by hand. It is a CLI door only, with no button. Wire it through `setup`'s options and the CLI's usage line (`cli/src/main.zig:13`). Check how `koompi update` reaches `./setup update` on the git route first.
6. **btrfs installs.** Call `koompi-snapshot --pre-update` before deps and setups, as the packaged route does (`dots/.local/share/koompi/libexec/update:496-506`, `tests/test_snapshot_pre_update.sh`). It exits 0 with an explanation where there is no snapper `root` config, as on this machine.
7. **Say what is not undone:** packages and the sudo setups. Put this in the `--back` help and in `docs/manual/10-updates-and-going-back.md`.

## Facts the lead checked (claims: check them)

- `sdata/install/update.sh` `run_update`: dump defaults, `update_pull`, `rerun_from_pulled_tree` (re-exec once), deps, setups, `install_files`, `setup_services`, `migrate_config_defaults`, `record_repo_path`, `reload_session`.
- The founder's machine updates from its own dev checkout (`~/.local/state/koompi/repo-path` is the repo). He usually commits and then deploys, so HEAD before the pull often equals HEAD after. The last good commit is what matters, not the HEAD before the pull.
- `reload_session` defers the shell restart while locked. Never restart `qs` under a lock.

## Owns

- `sdata/install/update.sh`, `sdata/install/files.sh` (only what this needs), `sdata/lib/common.sh` (only what this needs), `setup` (option parsing), the usage line in `cli/src/main.zig`;
- `docs/manual/10-updates-and-going-back.md`;
- new tests.

`zig build` goes through `heavy.sh`.

## Done means

- A test that fails without the change: an update to a commit whose config makes `hyprctl configerrors` report an error ends with the last good commit's files installed, `config.json` restored, the commit held, and one notice. Use stubs for `hyprctl`, `qs` and `notify-send` in a temp HOME, as `tests/test_update_from_git.sh` does.
- A test for: the hold lifting when HEAD moves; no go-back while locked or with no session; `--back` with no last good commit refusing; `git worktree list` unchanged afterwards.
- `test_update_*`, `test_snapshot_pre_update`, `test_hypr_overrides_survive_update` and the static tests pass.
- Report what the founder sees on his next `koompi update` (no last good commit yet, so the first passing update records one).
