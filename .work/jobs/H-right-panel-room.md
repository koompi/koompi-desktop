# H. The right panel follows the bar, clean, with room for notifications

Wave 3. Depends on A and B: your base contains both. Read B's report (the lead gives you its path) for `BarCutFill`'s real names before you start, and A's (`.work/reports/A-report.md`) for the scheme's tokens.
Design: `docs/design/bar-surfaces-2026-12.md`, sections 5 and 10, item 6.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/` (under `dots/.config/`), `tests/` or `docs/`.

## Why

The founder, 2026-12-03, with a screenshot of the island open beside the right panel (`/home/userx/Pictures/Screenshots/2026-12-03/screenshot-2026-12-03_12.29.23.png`; read it): "make the right sidebar UI design, especially [its] clean background, like the island. Compare the two." Asked how, they picked "follow the bar": light glass with dark text when the bar is, dark when the bar is dark; one flat surface, no wallpaper wash, no purple outline.

What the screenshot shows, side by side:

- The island is one flat surface in the bar's tone. Text is neutral; the accent appears once.
- The panel is a translucent `colLayer0` wash over a blurred wallpaper, with a 1 px `colPrimary` outline whenever it has focus (`sidebarRight/SidebarRightContent.qml:133-138`). Six of its twelve tiles are full-accent plates. Two labels are cut ("Mic noise redu…", "Cleans up your voic…"). Quick settings take about 780 of the panel's 1150 px at 1920x1200, and the fifth notification is cut.

## Goal

The panel is the bar's surface in the bar's colours, like the attached island: one flat fill, neutral text, the accent only where something is on. The notifications get at least half the panel, and no label is cut.

## Owns

- `modules/koompi/sidebarRight/**`, `modules/koompi/controlCenter/**`
- `hypr/hyprland/rules.lua`: one layer rule, `quickshell:sidebarRight` at `ignore_alpha 0.2`, placed after the `quickshell:.*` catch-all as A's `quickshell:island` rule is
- one optional colour property each (or one optional scheme object), default unchanged, in the shared widgets the panel draws through and cannot colour today: `modules/common/widgets/Notification{Group,Item,ActionButton,AppIcon,GroupExpandButton,ListView}.qml`, `StyledSlider.qml`, `DialogButton.qml`, `DialogListItem.qml`, `MaterialTextField.qml`, `GroupButton.qml`, `StyledIndeterminateProgressBar.qml`. The notification popups use the same rows and stay the theme's: prove they are unchanged.
- `tests/test_control_center.sh`, `tests/test_notification_center.sh`, `tests/test_sidebar*.sh` only where an assertion is about a colour or a height you changed
- new `tests/test_right_panel_bar_surface.sh`

Not yours: `modules/koompi/bar/BarCutFill.qml` (B's; if it lacks something you need, say what in your report), `StyledProgressBar.qml` and `StyledToolTip.qml` (B added their colour properties; use them).

## Steps

1. **Measure first.** With the default tile set and with the founder's twelve, the height of each block at 1920x1200 and at 1366x768. Put the numbers in the report before changing anything.
2. **One scheme.** The panel finds the bar on its screen (`BarSurface.bars[screen.name]`) and paints with its `barScheme`. With no bar on that screen (bar off, vertical, or none), it answers the theme's tokens under the same names, as B's island does detached. Pages never ask which.
3. **Fill.** `BarCutFill` with the panel's band (its top to its bottom, in px from the screen's top). Glass bar: the scheme's glass at the band's tint. Solid bar: the bar's surface. No `colLayer0` wash. The new layer rule lets the glass blur at the bar's floor; the fill's alpha stays at or above 0.2 on every frame.
4. **Outline.** The `colPrimary` outline goes. The panel's edge is a 1 px `separator` at all times (or none, if the fill holds its edge in the four cases: say which and show it). The keyboard cue the outline carried (`Window.active`, see the comment at line 135) moves to the focused control: every control reachable by `Tab`, `Down` or `Up` shows a focus ring in the scheme. Prove it with a keyboard walk in screenshots.
5. **Colours.** Every `Appearance.colors.*` and `Appearance.m3colors.*` under `sidebarRight/**` and `controlCenter/**` becomes a scheme token (B's map: `colOnLayer*` to `fg`, `colSubtext` and `colOnSurfaceVariant` to `subtext`, `colLayer1..4` to `element`/`group`, their hover and active to `hover`/`pressed`/`elementActive`, the primary family to the accent family, error to the error pair). Every `StyledText` and `MaterialSymbol` sets its colour. The shared widgets get the scheme passed in.
6. **Calm tiles.** An off tile: an `element` plate, icon and label in `fg`, second line in `subtext`. An on tile: an `elementActive` plate with its icon in `accent`; the label stays `fg`. No tile is a full-accent plate. On is told from off without colour alone: the second line says the state, or the plate's contrast against the off plate is 1.5:1 or more; say which you used. Load the `ui-design` skill before you settle the tiles and send the lead a crop of both states in the four cases before you carry the rule through every page.
7. **Room.** The tile grid shows a bounded number of rows; the rest is one step away (a "More" row, or the pencil), and what the user reorders to the top is what shows. Do not remove a tile from anyone's set and do not change a default without saying which.
8. **Labels.** A tile's label and second line fit: shorten the English strings that cannot (name each), and let a label that still does not fit in Khmer or German wrap to two lines before it is cut.
9. **Notifications** take the room the grid gives up and scroll inside the list.
10. **Motion.** The panel's fill and colours change with the bar over the same frames (they arrive through `barScheme` and the fill, already animated: add no `Behavior` on them). Its own tint change (the band's tint as the panel opens) runs on `Appearance.animation.elementMoveFast`. A tile switching on or off fades its plate and icon on that role. Opening and closing keep today's motion.
11. **Nothing else** about what a tile does, the drawers, the header, the keyboard path or the notification popups changes.

## Acceptance

- Over a bright and a dark wallpaper, dark and light mode (the bar's four cases, flipped and not), and with the bar glass and solid: the panel's fill matches the bar's tone, and every text in the panel (main page, each drawer, the edit page, a notification with actions) is 4.5:1 against the fill, measured on the screenshot for the faintest text per page.
- With a window under the panel, the window does not show through sharp.
- `grep -rnE "Appearance\.(colors|m3colors)\." modules/koompi/sidebarRight modules/koompi/controlCenter` prints nothing, or only lines you name with a reason.
- A notification popup (not in the panel) is pixel for pixel today's.
- The bar going glass to solid with the panel open: panel and bar change over the same frames, no jump, no flash clear.
- No full-accent tile. On and off are told apart in each of the four cases (crops).
- 1920x1200 with twelve tiles: the notification list is at least half the panel's height. 1366x768: at least three notifications are whole.
- No label cut in English, Khmer or German (screenshots of each).
- Every tile reachable by pointer and by keyboard; `Down`/`Up` still walk the panel; the focused control is visible without the outline.
- A user's stored tile order is honoured; nothing in their config is rewritten.
- Reduce Motion: colours 100 ms or less, moves none.

## Tests

- `tests/test_right_panel_bar_surface.sh` (new): static, no theme colour token under the two folders (the scan proves itself on a fixture first) and every `StyledText` and `MaterialSymbol` has a `color:`; runtime, the real panel with a stand-in bar registered in `BarSurface` whose scheme is flipped: the fill and one text colour follow it; flip it and sample every frame: one shared progress with the bar's, landing within 200 ms, the alpha floor, both Reduce Motion cases; no bar on the screen: the theme's tokens. Fails on base.
- `tests/test_control_center.sh`, `tests/test_notification_center.sh`: the heights at both sizes, and every tile reachable. The half-height assertion fails on base.

## Hand-off

- The before and after heights.
- Screenshots from `hyprshot.sh`: the panel beside the open island in the four cases, glass and solid; a tile on and off, enlarged; the keyboard walk; both sizes; English, Khmer, German.
- A frame sequence of the bar going glass to solid with the panel open.
- The contrast numbers per page.
- Each shared widget you gave a property, and its default; how you proved the popups unchanged.
- Each string shortened, old and new.
- The paragraph for `docs/navigation.md` (the right panel's section).
