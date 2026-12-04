# M. The bar's menus and its own buttons and indicators

Added 2026-12-04. Base: `dev` with A, B, D, E, F, G, I. Jobs H (right panel), J (assistant window), K (display scale) and the other two of L, M, N run beside you.
The audit is `/home/userx/workspace/koompi/koompi-desktop/.work/reports/audit-bar-hung.md`: read all of it; your findings carry the file:line, the fault and the smallest fix. Verify each against the code before you change it; where the audit is wrong, say so.

## Why

The founder, 2026-12-04, with a screenshot of a bar-hung surface (`/home/userx/Pictures/Screenshots/2026-12-04/screenshot-2026-12-04_19.26.14.png`): "Review and fix all UI as such", for everything that hangs off the bar. The faults they named: wallpaper-theme colours (purple accent, cream card) instead of the bar's; tooltips that cover controls; loose layout and spacing; loud filled accent buttons. Settled rules (design doc `docs/design/bar-surfaces-2026-12.md`, reports A and B): a bar-hung surface is the bar's fill (`BarCutFill`) in the bar's scheme (`BarScheme`); text is `fg` or `subtext`, never the accent (accent text read 4.06-4.24:1 on flipped glass); the accent is for graphics that are on (3:1); no full-accent plate; no `Behavior` on a scheme colour; no `Appearance.colors.*`/`m3colors.*` on these surfaces; with no bar on the screen the scheme answers the theme under the same names.

Read-only for you: `bar/BarScheme.qml`, `bar/BarCutFill.qml`, `common/widgets/DialogButton.qml`, `common/widgets/RippleButton.qml` (H changes both: pass colours at your call sites through the properties your base has), `sidebarRight/**`, `controlCenter/**`, `hypr/**`, `aiChat/**`, `intelligence/**`, `translations/`, `docs/navigation.md`, and the founder's nine files. If you need one changed, write the exact edit in your report.

Load the `ui-design` skill before settling a look. Shots in the four cases (dark and light mode, bar flipped and not) plus the solid bar, read in full; contrast measured on the composited pixels. Do not run the full suite; the lead runs it. Report at `/home/userx/.tmp/<JOB>-handoff/<JOB>-report.md`: what changed and why, measurements, shots, strings added or orphaned, the navigation sentences, and what you could not do.

## Scope: audit findings 3, 6, 7, 8 and the two edge fixes of 2 (the audit's "J2")

The tray menu is the same surface as the tray list it hangs from (no `colLayer0` card). Toggled bar buttons mark "on" in the scheme (`elementActive`, or the accent on the glyph), not a theme plate. The bar's graphics (media, resources, pomodoro, battery, mode indicators) take the scheme's accent family and its error pair; say what a warning and an error look like in each case and measure them at 3:1. The global menu's selection is `elementActive`, not a hard-coded green. `SysTrayListRow`'s and `ScrollHint`'s tips open away from the row and the bar.

## Owns

- `koompi/bar/SysTrayMenu.qml`, `SysTrayMenuEntry.qml`, `SysTrayList.qml`, `SysTrayListRow.qml`, `SysTrayItem.qml`
- `koompi/bar/GlobalMenuPopup.qml`, `GlobalMenuEntry.qml`
- `koompi/bar/BarPanelButton.qml`, `UpdateBadge.qml`, `AssistantButton.qml`, `BarContent.qml` (the one line the audit names)
- `koompi/bar/Media.qml`, `Resource.qml`, `Pomodoro.qml`, `BatteryIndicator.qml`, `ModeIndicators.qml`, `ScrollHint.qml`
- `koompi/verticalBar/Resource.qml`, `BatteryIndicator.qml`, `VerticalBarContent.qml` (the one line the audit names)
- `tests/test_bar_menu_glass.sh`, `tests/test_bar_contrast.sh`, `tests/test_tray_one_button.sh`, `tests/test_tray_icon_tint.sh`; a new test if none of these can carry an assertion

Tooltip colours are job N's (`PopupToolTip` reads the scheme from its window): do not colour tips here. `WindowActionsMenu.qml` and `Workspaces.qml` are the founder's.

## Acceptance

In the four cases and solid: no theme colour on the bar or its menus; every graphic 3:1, every text 4.5:1; low battery and an error state still read as such without colour alone; the menus' tips never cover their row or the bar.
