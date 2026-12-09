# W1R: tests, docs, CI and the repository

Contract: `.work/jobs/CONTRACT.md`. Evidence: `/home/userx/.tmp/AUDIT-handoff/lead/handbacks/D.md` (D1-D34), `E.md` (E19), `C-I.md` (C-I2), `B.md` (B203); the auditor's lists are in `/home/userx/.tmp/AUDIT-handoff/D/work/`. Handoff dir: `/home/userx/.tmp/W1R-handoff/`.

## Your IDs

Part 1, fixes:
- **D23** CI's Tests workflow (`.github/workflows/tests.yml`) is almost certainly red on every push: a 16-name skip list against about 95 tests that skip on tools the image lacks. Make it honest by construction (the suite decides what skips, not a hand list), so a green run means what ran passed. You cannot push: show the change against the image's tool list by reading, run what you can locally (the same `run.sh` with the tools the image lacks hidden from `PATH`, if that is practical), and say what only a real CI run will prove.
- **D17** the file-length ratchet never lowers an allowance after a file shrinks (`tests/test_file_length.sh`, `tests/file-length-allow.txt`). With a test (or a case in the same test) that fails without the fix. Also C-I2's line 29, which excludes the deleted `installer/zig-pkg`.
- **D24-D27, E19** what teaches the desktop is wrong: the agents' koompi skill (`docs/agents/SKILL.md`, which `.claude/skills/koompi` links to) says hooks and plugins are unbuilt; the README status table is wrong (it should end at the bar-surfaces campaign, closed 2026-12-07, and today's releases); `docs/navigation.md`'s "Phase 2, not yet built" list holds built or cut things; `docs/manual/05-the-strip-along-the-top.md:56` says the update glyph shows a count; `docs/manual/01-coming-from-mac-or-windows.md:26` lists a sound glyph that does not exist. Check every claim against the code, not against another doc. B203's `README.md:156` and the `README.md:171` link to `sdata/deps-info.md` (W1Y deletes it) are yours; so is `docs/design/koompi-os-iso-plan.md:81` (C-I2).

Part 2, delete:
- **D1** end-4's GitHub automation: auto-close-issue, the AI moderator on every issue, dump-github-context, and the svg.
- **D3** `licenses/LGPL-3.0.txt` ("likely"): delete only if no file in the tree carries or needs that licence (headers, `UPSTREAM.md`, `LICENSE`, PKGBUILD `license=`); otherwise leave it and say which file needs it.
- **D22** stale `.gitignore` lines (the first two verified, the rest likely; prove each).
- **D10, D11, D13** fold `tests/test_sidebar_drawer_binds.sh`, `tests/test_bar_status_clickable.sh` and `tests/test_panel_under_bar.sh` into the live tests that already cover them: each assertion either exists in a live test already (name it) or moves there; then the static file goes. A live test you change runs through `heavy.sh`, before and after.

## Yours

`.github/**`, `licenses/**`, `.gitignore`, `README.md`, `docs/**` (except lines another job deletes along with its own code), `tests/run.sh`, `tests/test_file_length.sh`, `tests/file-length-allow.txt`, the three static tests above and the live tests they fold into.

## Not yours, though close

- `docs/brainstorm/` and the parked SD design set (Part 3, 18); `.work/` tracking and `AGENTS.md` (19); `FUNDING.yml` and the issue templates (20): stay.
- D4 (`qt_menus.sh`) is done by the lead; D5 is W1S's; D8 is W1Y's. Every other D ID is a later wave.
- `~/.config/koompi/TODO.md` and `DONE.md` are the lead's.

## Proof the lead will want

- `test_file_length.sh` failing on the old ratchet and passing on yours; the folded tests' assertions mapped one to one (old file:line to new file:line).
- For D23: the old and new skip logic side by side, the image's tool list, and the local run that stands in for CI.
- For each doc claim you change: the code line that proves the new words.
