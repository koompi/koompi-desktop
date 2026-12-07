# L. The bar's popups are cut from the bar

Added 2026-12-04. Base: `dev` with A, B, D, E, F, G, I. Jobs H (right panel), J (assistant window), K (display scale) and the other two of L, M, N run beside you.
The audit is `/home/userx/workspace/koompi/koompi-desktop/.work/reports/audit-bar-hung.md`: read all of it; your findings carry the file:line, the fault and the smallest fix. Verify each against the code before you change it; where the audit is wrong, say so.

## Why

The founder, 2026-12-04, with a screenshot of a bar-hung surface (`/home/userx/Pictures/Screenshots/2026-12-04/screenshot-2026-12-04_19.26.14.png`): "Review and fix all UI as such", for everything that hangs off the bar. The faults they named: wallpaper-theme colours (purple accent, cream card) instead of the bar's; tooltips that cover controls; loose layout and spacing; loud filled accent buttons. Settled rules (design doc `docs/design/bar-surfaces-2026-12.md`, reports A and B): a bar-hung surface is the bar's fill (`BarCutFill`) in the bar's scheme (`BarScheme`); text is `fg` or `subtext`, never the accent (accent text read 4.06-4.24:1 on flipped glass); the accent is for graphics that are on (3:1); no full-accent plate; no `Behavior` on a scheme colour; no `Appearance.colors.*`/`m3colors.*` on these surfaces; with no bar on the screen the scheme answers the theme under the same names.

Read-only for you: `bar/BarScheme.qml`, `bar/BarCutFill.qml`, `common/widgets/DialogButton.qml`, `common/widgets/RippleButton.qml` (H changes both: pass colours at your call sites through the properties your base has), `sidebarRight/**`, `controlCenter/**`, `hypr/**`, `aiChat/**`, `intelligence/**`, `translations/`, `docs/navigation.md`, and the founder's nine files. If you need one changed, write the exact edit in your report.

Load the `ui-design` skill before settling a look. Shots in the four cases (dark and light mode, bar flipped and not) plus the solid bar, read in full; contrast measured on the composited pixels. Do not run the full suite; the lead runs it. Report at `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`: what changed and why, measurements, shots, strings added or orphaned, the navigation sentences, and what you could not do.

## Scope: audit findings 1 and 5, and the popup buttons of 4 (the audit's "J1")

`StyledPopup` becomes the bar's surface: fill from `BarCutFill`, the scheme exposed on the popup window, a hairline `separator` edge, no shadow, rows in `fg`/`subtext`. Mind the trap in the audit: the namespace `quickshell:popup` has `ignore_alpha = 1`, so glass there is not blurred; `quickshell:barMenu` already has the bar's rule. `WorkspaceHelp` uses the same surface instead of its own copy. "Update now" and the default `DialogButton`s become neutral plates with `fg` text. Fix spacing and alignment you find in these popups while you are there (one spacing scale, aligned value columns, tabular figures for numbers that change).

## Owns

- `koompi/bar/StyledPopup.qml`, `StyledPopupHeaderRow.qml`, `StyledPopupValueRow.qml`
- `koompi/bar/ClockWidgetPopup.qml`, `UpdatesPopup.qml`, `BatteryPopup.qml`, `ResourcesPopup.qml`, `AgentUsagePopup.qml`, `WorkspaceHelp.qml`
- `koompi/verticalBar/VerticalMedia.qml`
- `tests/test_popup_clamp.sh`, `tests/test_bar_keys.sh`, `tests/test_update_now_runs.sh`, `tests/test_workspace_help_onscreen.sh`; new `tests/test_bar_popup_surface.sh` (fill, alpha floor, no theme colour, text contrast, the switch's motion per the contract)

## Acceptance

Every popup in the four cases and solid: the bar's fill, blurred on glass, text 4.5:1 or more, no theme patch, no accent plate. The vertical bar and a bottom bar still place and clamp them. Motion as the contract says when the bar's tone flips with a popup open.
