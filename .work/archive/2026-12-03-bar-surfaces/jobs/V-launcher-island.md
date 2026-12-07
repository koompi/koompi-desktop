# V. The logo on the left opens the apps, in a surface that hangs from the bar

Added 2026-12-05. Base: `land-bar-surfaces` (dev plus the island's half logo and the no-seam fill).
Paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `tests/` or `docs/`.

## Why

The founder, 2026-12-05, after seeing the island hang from the bar with no line: "apply this design concepts and design philosophy to a launcher where we click on the logo on the left, and then it will launch some kind of an island that display the apps to open, similar to how Mac do with their launcher."

Today:

- The logo at the bar's left end (`modules/koompi/bar/AssistantButton.qml`) opens the assistant window (`GlobalStates.intelligenceOpen`), and is hidden when the AI policy is off.
- The Launchpad (`modules/koompi/launchpad/**`, `GlobalStates.launchpadOpen`, layer `quickshell:launchpad`) is a full-screen sheet on the Overlay layer, 7x5 icons per page, opened by the pinch gesture (`hypr/hyprland/general.lua:46`), IPC and global shortcuts. It already orders apps by use (`services/LaunchpadUsage.qml`), filters as you type, pages by swipe, wheel and keys, and launches through `LauncherSearch.launch`.

The design standard is the memory note `design-philosophy` (read `/home/userx/.claude/projects/-home-userx-workspace-koompi-koompi-desktop/memory/design-philosophy.md`): one surface, one way to do each thing, defaults over options, detail you can feel; no wallpaper-tinted colours, no loud filled accent plates, tooltips never cover controls.

## The shape (the lead's decisions; say in the report where you had to differ)

- **One launcher, not two.** The full-screen sheet goes. The Launchpad becomes a card that hangs from the bar's lower edge at the left, under the logo, in the bar's own fill, with no line at the join: the same construction the island uses since 9eb3b296a (read that commit, `modules/koompi/island/IslandWindow.qml` and `/home/userx/.tmp/P-handoff/P-report.md` section 5). Every door opens this one card: the logo, the pinch gesture, the IPC target and the global shortcuts. Do not leave a second launcher behind an option.
- **The logo is its button.** Clicking the left logo toggles the card; the logo shows the toggled plate while it is open, as bar buttons do. The logo is always there, whatever the AI policy. The assistant keeps its other doors (Super+A, the island's Ask); it loses this one. The "answer finished" dot on the left logo goes with it: move it to the island's half logo if that is a few lines in files you own, otherwise drop it and say so.
- **Size.** As big as choosing an app needs and no bigger: a grid of 6 columns by 4 rows at 1920x1200 (5 by 3 when the screen is under 1000 px tall or 1400 px wide), icon about 56 px with the name under it on at most two lines, never elided mid-word in Khmer or German if a second line would fit. Left edge on the bar's left edge with the bar's corner treatment; if the bar is a floating or vertical bar, follow what the island and the right panel do there.
- **Content, top to bottom:** the search field (focused on open; typing filters apps as it does today; placeholder "Search apps"), the grid, the page dots. Nothing else: no category tabs, no headings, no settings gear. The first page is the apps used most, as today.
- **Motion.** Opens downward out of the bar on the same progress and roles the island uses, the content fading in behind the edge; closes the same way back. Reduce Motion: fade only, 100 ms or less. No frame where the card is detached from the bar or shows a line at the join.
- **Closing.** Escape, a click outside, the logo again, launching an app, and opening another bar surface (the island, the right panel, a bar menu) each close it. Only one surface hangs from the bar at a time. Focus returns to the window that had it.
- **Keyboard.** As today: arrows move, Enter launches, PageUp/PageDown turn the page, typing filters. Add a visible focus ring in `fg` (see `controlCenter/CcFocusRing.qml`), not an accent plate.
- **Colours.** Everything reads the bar's scheme (`barScheme` / what the island reads), so it follows the bar in dark, light, glass and solid. The selected app: a neutral plate (`elementActive`) and the ring; no accent fill. A launching app keeps its present pulse.
- **Other monitors.** The card opens on the monitor whose logo was clicked; by gesture or shortcut, on the focused monitor. A monitor with no bar or with a fullscreen window: say what you did and why. Mind the crash this repo already had: a layer window whose `visible` depends on its own `screen` kills quickshell 0.3.2 (P's report, top). Read `screen` from the owner, never from the window itself.

Load the `ui-design` skill before you settle the card.

## Owns

- `modules/koompi/launchpad/**`, `modules/koompi/bar/AssistantButton.qml` (rename it to what it now is, and fix its users)
- `GlobalStates.qml`: only what closing-each-other needs
- `hypr/hyprland/rules.lua`: the `quickshell:launchpad` lines
- `tests/`: a new `tests/test_launcher_card.sh`, and existing tests only where they read something you moved
- `docs/navigation.md` and `docs/manual/*` where they describe the Launchpad or the left logo

Not yours: `translations/` (list every string added, changed or orphaned in the report; the lead adds them), `services/**` (say what is missing), `modules/common/**`, the island and the right panel beyond the lines that make surfaces close each other, `modules/koompi/bar/StyledPopup.qml`, `GlobalMenuPopup.qml`, `SysTrayList.qml` and `BarCutFill` (job U is changing them now), `.work/`.

## Acceptance

1. Clicking the left logo opens the card under it; it is joined to the bar with no line (the seam measure from P's `seam.py`: at most 2) over a busy and a calm wallpaper band, in dark and light, glass and solid bar.
2. At 1920x1200 and 1366x768 the card fits, nothing is cut, and the wallpaper and windows stay visible beside it. No full-screen sheet or dim remains.
3. Every door (logo, pinch, IPC `launchpad toggle/open/close`, the global shortcuts) drives the same card. `grep` finds no second launcher.
4. Each way of closing works, mid-animation too, without a flash; focus returns.
5. Text contrast 4.5:1 or more everywhere on the card, measured over the busy band in dark and light.
6. Names in English, Khmer and German: none cut that a second line would have fitted.
7. Two outputs: opening on one, focus moving to the other, 200 switches, no crash (follow `tests/island-two-outputs-session.sh`).
8. The logo is present with the AI policy off.

## Tests

`tests/test_launcher_card.sh` (new) for 1-4, 7 and 8; show it failing on the base. A `test_*.sh` that starts `qs` or Hyprland must contain its own `dbus-run-session … kwin_wayland --virtual` line, or keep the session in a non-`test_` helper run through `tests/with-nested-hyprland.sh` (see `tests/test_qs_isolation.sh`, and how `tests/test_island_two_outputs.sh` wraps its helper). Run the tests you touch, plus `test_file_length`, `test_translation_keys`, `test_settings_knobs_read`, `test_qs_isolation`, `test_manual_references`. Nested runs go through `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 bash tests/<t>.sh`. Do not run the full suite; the lead runs it. Never skip a test inside a run you make.

## Hand-off

Report at `/home/userx/.tmp/V-handoff/V-report.md`: what changed and why (file:line), the measurements, shots (crops of the nested session only: closed, opening mid-frame, open, typed query, at both sizes, dark and light), every string added, changed or orphaned, the branch and commits, and what you could not do. A worker's "done" is a claim; report real output, failures included.

## Amendment, 2026-12-05 (founder: "an island draw from the left viewport")

The card sits in the top-left corner, flush against the bar's lower edge and the screen's left edge, the mirror of the right panel, and slides in from the left edge on the right panel's motion roles while staying attached to the bar. Never full screen, no dim. The test asserts x=0, top on the bar's lower edge, and that mid-slide frames keep the top on the bar. The rest of the shape stands.
