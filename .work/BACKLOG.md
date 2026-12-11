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
