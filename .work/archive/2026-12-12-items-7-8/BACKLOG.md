# Campaign: the December wave, items 7 and 8

Goal: the founder, 2026-12-12: "lets start with the 3", meaning the December wave's items 7 and 8 (`docs/roadmap.md`).

Re-planned the same day by Claude with Fable:
- Root here is ext4, so item 7 became going back on the git route.
- The ISO's `/efi` move went to phase 4.
- Item 8's writer already keys by description, so what is left is the migration plus resolution, rotation and mirror.

Lead: the Opus main session. Workers: Opus, one job each, each in its own worktree cut from `dev`. Rules: `jobs/CONTRACT.md`.

The previous wave (items 1 to 6) is in `archive/2026-12-09-december-wave/`.

## Baseline

- **Full suite on `cc7ebc7f7`** (2026-12-10, the last merge; since then only the test fix `34851beba` and docs): 290 passed, 2 skipped, 3 failed.
  - Failed: `launcher_card` (a known flake), `qs_isolation` (fixed in `34851beba`) and `keyboard_bar_search_overview` (a flake, in TODO).
- **Known flakes:**
  - `test_launcher_card`;
  - `test_overview_tiling`;
  - `test_search_quicklook`;
  - `test_lazy_surfaces`;
  - `test_one_notice`'s Reduce Motion fade;
  - `test_keyboard_bar_search_overview`'s tray Escape;
  - a probe shell that vanishes with nothing in its log.

## Jobs

| Job | Title | Owns | Depends on |
| --- | --- | --- | --- |
| E1 | Going back from a bad update | `update.sh`, the parts of `files.sh` and `common.sh` it needs, `setup` options, the usage line in `cli/src/main.zig`, manual 10, tests | none |
| E2 | Old port-keyed monitor rules, migrated once | one new `sdata/migrations/` script, its test | none |
| E3 | Resolution, rotation and Extend/Mirror | `koompi-displays`, its stub and fixtures, `test_displays_*`, new Settings rows, `DisplaysConfig.qml` wiring, the Displays rows in `navigation.md` | none (it must keep `JQ_KEYS`'s key scheme, which E2 relies on) |

- **Merge order:** E2, E1, E3. The lead adds translation keys after the merge.
- **After the merge:** one full suite, then deploy while unlocked (`LockedHint=no`), then push `dev` and fast-forward `main`.
- **Deploy note:** E2's migration runs at the deploy. If the WAM monitor is unplugged then, its HDMI rule is dropped, and Rithy places it once in Settings.

## Log

- 2026-12-12 lead: items 1 to 6 archived. Fable consulted on 7 and 8, and its code claims checked:
  - `libexec/update:496-506` already snapshots on the packaged route;
  - `files.sh:235` syncs with `--delete`;
  - `refuse_if_pending` exists;
  - `is_named` blocks the default scale;
  - `koompi-install:220-221` has LUKS.

  Roadmap items 7 and 8 rewritten. E1 to E3 dispatched on the plan commit.
- 2026-12-12 lead: E2 reported (`05bc555c9`; 2 files +222). Read the migration. Re-ran test_monitor_rules_migration (10 PASS), migrations_installed, migrate_pending_run, displays_desc in its worktree: rc=0. Native = `availableModes[0]` (checked live by E2). No session: exits 1 on purpose (blocks later migrations; only machines with port rules reach that path). Merged into `e-merge` (`d4630e4c9`), plus lead `77213032a`: the exception line in `docs/agents/migrations.md`.
- 2026-12-12 lead: E3 reported (`5bf5cea4a`, `b4f7c5c8f`, `771f131ef`; 15 files +1045 -155). No stray escape codes in the tree (its patch round-trip had them). Re-ran displays_modes, scale, rate, desc, persist, file_length in its worktree: rc=0. Read the three two-display PNGs (Extend/Mirror, resolution waiting with the bar, mirrored card). Found: Hyprland 0.57.2 keeps a mirror when a rule omits `mirror`; the tool sends `mirror = ""`. `mode` untested in a real Hyprland (nested outputs have one mode): first real test is Rithy's WAM. Merged into e-merge; displays_modes, monitor_rules_migration, displays_desc, file_length rc=0 on the merge. 16 strings to add.
- 2026-12-12 lead: E1 reported (5 commits; 7 files +692 -27) plus an engine patch for files it did not own (`libexec/update`, `update-lib.sh`, a route test). Read goback.sh. Merged (`c14ec9313`); applied the patch as lead `99b529dd2` (moved one misplaced comment). On the merge: update_go_back, update_go_back_route, update_route, update_from_git, update_follow_main, update_transcript, snapshot_pre_update, hypr_overrides_survive_update, reload_while_locked, file_length, translation_keys, monitor_rules_migration, displays_modes rc=0. No Translation.tr strings; bash notice "The update did not start cleanly" accepted. Full suite next.
- 2026-12-12 lead: full suite on e-merge (`99b529dd2`): 296 passed, 2 skipped, 3 failed. `launcher_card` is the known flake (a 65 ms frame). Two came from this merge, both in tests, fixed in `c843ac58f` and rerun rc=0:
  - `qs_isolation` read E1's stub `exec -a "qs -c koompi"` as a live start; the name is now built from a variable.
  - `keyboard_settings_choices` reaches E3's Rotation row (the nested output is external; the rate row never showed there). It had no tool, and a change waits for Keep by design (`test_displays_rate_row`: another click while waiting does nothing), so the scan now gives it a stub and expects the selection held on the step back.
  Also rerun: every `test_displays_*`, file_length. Next: merge into dev, deploy.
- 2026-12-12 lead: merged into dev (`189c7813b`); job worktrees and branches removed. Deploy refused by the permission check (`./setup update --only-files -y`, unlocked, WAM connected), so it stopped there: not deployed, dev and main not pushed. Waiting on the founder.
- 2026-12-12 lead: Rithy deployed (`./setup update --only-files -y`, `koompi-migrate run`, 09:59). Checked: configerrors `[""]`; the new qs answers IPC, no QML errors in its log; the migration ran and left `desc:BOE 0x0CE0` and `desc:WAM HDMI 18250023` with the same modes and positions; nothing pending. Pushed dev and main. Campaign closed; TODO, DONE and the roadmap updated.
