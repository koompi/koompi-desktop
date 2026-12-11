# D2: say it is ours, and one name

Contract: `.work/jobs/CONTRACT.md`. Handoff dir: `/home/userx/.tmp/D2-handoff/`.

## Decided (roadmap "Decisions" 1 and 2, Claude with Fable, 2026-12-09)

- **The fork.** KOOMPI Desktop is a full fork of end-4's illogical-impulse, with no more porting. Nothing has been ported since the fork point, 2026-06-03.
  - It stays GPL-3.0.
  - The credit to end-4 stays, warm and visible.
  - "Not original work" and "our divergence is small" are no longer true and go.
- **The name.** People read "KOOMPI Desktop" everywhere: About, the tour, Settings, notifications, the README, the manual, os-release-like strings and the ISO's user-visible name.
  - "KOOMPI DE", "KOOMPI Hyprland" and "KOOMPI HD" go from what people read.
  - Paths, package names, commands, IPC names and config keys do not change: they say `koompi` already.
  - The ISO artifact's file name and release tag change at the next ISO build, only if `test_iso_release_tag.sh` and the workflows can take it cleanly. Otherwise list the exact edits for the lead.

## The job

1. Rewrite `UPSTREAM.md`:
   - what was inherited (the fork point `614f02e6`, what the shell started from);
   - what is KOOMPI's own now: the bar, the island, the right panel, one search, the overview, the assistant, the session, the services in Rust, the CLI and installer in Zig;
   - the licence, and how to credit and copy from upstream.
   Keep it factual: check each claim in the tree.
2. Rewrite the About page text in the shell to match, and keep the credit line.
3. Rename the user-facing strings. `git grep -nE 'KOOMPI (DE|HD|Hyprland)\b' -- ':!.work' ':!docs/design'` finds 37 lines. Decide each one: what people read changes; identifiers, archived plans and history do not. List them.
4. **You own `translations/*.json`.** Update the keys for every string you change, in all 14 languages, with careful translations. Keep `test_translation_keys.sh` passing.

## Owns

`UPSTREAM.md`, `README.md`, `docs/manual/**`, the About page's QML and every file whose only change is the name, `translations/*.json`, and any ISO name lines (as above).

## Done when

- `test_translation_keys.sh`, `test_file_length.sh`, `test_manual_references.sh` (if present), and every test that names a file you touched all pass.
- A render of the About page in light and dark at 1920x1200 shows the new text, and nothing is truncated in Khmer, if Khmer strings exist for it.
- The report lists every renamed occurrence and every occurrence left on purpose, each with its reason.
