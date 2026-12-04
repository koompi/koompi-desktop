# N. Tooltips that cover nothing, and the island's controls

Added 2026-12-04. Base: `dev` with A, B, D, E, F, G, I. Jobs H (right panel), J (assistant window), K (display scale) and the other two of L, M, N run beside you.
The audit is `/home/userx/workspace/koompi/koompi-desktop/.work/reports/audit-bar-hung.md`: read all of it; your findings carry the file:line, the fault and the smallest fix. Verify each against the code before you change it; where the audit is wrong, say so.

## Why

The founder, 2026-12-04, with a screenshot of a bar-hung surface (`/home/userx/Pictures/Screenshots/2026-12-04/screenshot-2026-12-04_19.26.14.png`): "Review and fix all UI as such", for everything that hangs off the bar. The faults they named: wallpaper-theme colours (purple accent, cream card) instead of the bar's; tooltips that cover controls; loose layout and spacing; loud filled accent buttons. Settled rules (design doc `docs/design/bar-surfaces-2026-12.md`, reports A and B): a bar-hung surface is the bar's fill (`BarCutFill`) in the bar's scheme (`BarScheme`); text is `fg` or `subtext`, never the accent (accent text read 4.06-4.24:1 on flipped glass); the accent is for graphics that are on (3:1); no full-accent plate; no `Behavior` on a scheme colour; no `Appearance.colors.*`/`m3colors.*` on these surfaces; with no bar on the screen the scheme answers the theme under the same names.

Read-only for you: `bar/BarScheme.qml`, `bar/BarCutFill.qml`, `common/widgets/DialogButton.qml`, `common/widgets/RippleButton.qml` (H changes both: pass colours at your call sites through the properties your base has), `sidebarRight/**`, `controlCenter/**`, `hypr/**`, `aiChat/**`, `intelligence/**`, `translations/`, `docs/navigation.md`, and the founder's nine files. If you need one changed, write the exact edit in your report.

Load the `ui-design` skill before settling a look. Shots in the four cases (dark and light mode, bar flipped and not) plus the solid bar, read in full; contrast measured on the composited pixels. Do not run the full suite; the lead runs it. Report at `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`: what changed and why, measurements, shots, strings added or orphaned, the navigation sentences, and what you could not do.

## Scope: audit findings 2, 9, 10, the island half of 4, and "Other improvements" 1 to 3 (the audit's "J3")

Also, from the founder the same evening: "After Super + O, then switch to timer example, the animation is glitchy. Please fix that too." Super+O opens the island on Ask; reproduce the switch from Ask to Timer (and every other pair, both directions, by key, by dot and by scroll) in the nested harness with frames 16 ms apart or as close as it gets, find what jumps (the card's height, the page's position, a clip, the dots, focus moving the field, two animations on different clocks), and make it one move on one progress per the contract's Motion section. Their live island was the old one, so first say whether dev still does it and show the frames.

- **Tooltips.** No tip may intersect its own control or a sibling control. In the island and the bar's surfaces a tip is a `PopupToolTip` that points out of the surface, with a dwell (not `delay: 0`), in the scheme's colours; where the glyph or label already says it, there is no tip. Shared widgets get optional properties only; defaults and every other user unchanged (prove with one user outside the bar).
- **Page dots.** Draw them as the page icons `IslandPages.qml` already defines, the current one marked; that removes the "Timer" tip that sat on Resume and Reset.
- **Buttons.** `IslandPill`'s `primary` and the media play disc stop being full-accent plates: a neutral plate (`elementActive`) with `fg`, the primary told apart by weight or plate, not colour.
- **Layout.** The audit's finding 9: stopwatch laps against the time, tabular figures on lap digits, the timer tabs' inset, the left-heavy Pomodoro page, the lyrics source line. One spacing scale across pages; no dead band above the dots.
- **Detached** (vertical bar, hidden bar, `cornerStyle 1`): the card stays the theme's surface, as the design doc settled, but the same button and text rules hold there: no full-accent plate, no accent text.

## Owns

- `common/widgets/StyledToolTip.qml`, `StyledToolTipContent.qml`, `PopupToolTip.qml`
- `koompi/island/**`
- `tests/test_island_*.sh`; new `tests/test_island_page_switch.sh` (per-frame samples across a switch) and a tooltip-geometry assertion

After the founder commits, the lead changes the tip at `bar/Workspaces.qml:275`: write the exact edit in your report.

## Acceptance

The page switch: every animated value starts and lands on the same frame, inside 200 ms, no frame where the card is the wrong height or a page is half-clipped; both Reduce Motion cases. No tooltip rectangle intersects a control (asserted from geometry). No accent plate or accent text in any page, attached or detached. Every page's crops in the four cases, before and after.
