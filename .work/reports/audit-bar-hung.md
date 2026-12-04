# Audit: what hangs off the bar (right panel excluded)

Read-only, on `dev` at `fa1a15322` plus the founder's uncommitted tree. Nothing was run; every claim is from the source, the founder's screenshot and B's crops. Paths are under `dots/.config/quickshell/koompi/modules/` unless they start with `tests/` or `hypr/`.

The four faults: (1) wallpaper-theme colours, (2) tooltips covering controls, (3) layout and spacing, (4) loud filled accent buttons.

Two things I could not confirm without running the shell, marked "unverified" where they appear: exactly where Qt puts an in-window tooltip that does not fit above its control, and whether the "New desk" tooltip is visible at all.

## Findings, most severe first

### 1. Every StyledPopup is a theme card (fault 1, 3). Six popups, one fix.

`koompi/bar/StyledPopup.qml:142` fills with `Appearance.m3colors.m3surfaceContainer`, `:150` borders with `Appearance.colors.colLayer0Border`, and `:131` draws a shadow. This is the cream card of the screenshot. Its rows take theme text: `StyledPopupHeaderRow.qml:18,28` and `StyledPopupValueRow.qml:15,20,26` use `colOnSurfaceVariant`.

Users, all in the bar or vertical bar (waffle has its own popups, so nothing outside breaks):
- `bar/ClockWidgetPopup.qml:59` (`colOnSurfaceVariant`)
- `bar/UpdatesPopup.qml:32,40` (`colOnSurfaceVariant`, `colSubtext`), and see finding 4 for its button
- `bar/BatteryPopup.qml`, `bar/ResourcesPopup.qml`, `bar/AgentUsagePopup.qml` (rows only)
- `verticalBar/VerticalMedia.qml:71-88` (`:85` `colOnSurfaceVariant`)
- instantiated from `bar/ClockWidget.qml:53`, `Resources.qml:50`, `BatteryIndicator.qml:48`, `AgentUsageIndicator.qml:65`, `UpdateBadge.qml:59`, `verticalBar/{VerticalClockWidget:58,BatteryIndicator:39,Resources:42}`

Smallest fix, all in `StyledPopup.qml`:
- Add a `BarCutFill { screen: root.barWindow?.screen; top/bottom: the card's band }` and fill `popupBackground` with `fill.color`.
- Expose `readonly property BarScheme barScheme: fill.scheme` on `popupWindow`. That is the name the bar window uses (`bar/Bar.qml:72`), so any bar widget placed in a popup resolves `QsWindow.window?.barScheme` unchanged.
- Border: the hairline the bar's menus use, `scheme.lightText ? Qt.rgba(1,1,1,0.16) : Qt.rgba(0,0,0,0.16)` (`SysTrayList.qml:241`).
- Drop `StyledRectangularShadow` on glass: it would show through the fill. The bar's menus have none.
- In the two row components map `colOnSurfaceVariant` to `fg` for the header and value, `subtext` for the label and icon.

Trap: the layer namespace is `quickshell:popup` (`StyledPopup.qml:100`) and `hypr/hyprland/rules.lua:213-214` sets `xray = false` and `ignore_alpha = 1` on it, so glass there is not blurred. Use `quickshell:barMenu` (`rules.lua:191-192`, already blurred from 0.2 alpha, no animation) and no Lua change is needed; H owns a line of `rules.lua` in the other branch. `tests/test_popup_clamp.sh` and `tests/test_bar_keys.sh` name the popup and may name the namespace.

On a vertical bar `BarSurface.bars` probably has no entry, so `BarCutFill` falls back to `colBarBackground` and its own unflipped scheme (`BarCutFill.qml:15-22`). That is acceptable and should be stated in the job.

Spacing: the card pads 10 (`:136`), rows space 4 or 5 (`StyledPopupHeaderRow.qml:11`, `StyledPopupValueRow.qml:12`), `ResourcesPopup.qml:17,21,28` uses 12, 8, 4, `UpdatesPopup.qml:46-47` uses 6. None are on the `Appearance.spacing` ladder (2, 5, 10, 16). `ResourcesPopup.qml:27,56,84` puts `StyledPopupValueRow` (a RowLayout) inside a plain `Column`, so `Layout.fillWidth` on the value (`StyledPopupValueRow.qml:23`) does nothing and the three values are ragged instead of right-aligned; make those `ColumnLayout`.

### 2. Tooltips land on the controls next to them (fault 2). One shared cause.

`common/widgets/StyledToolTip.qml` is a Qt Quick Controls `ToolTip`: an item inside the same window, placed above its parent, with `delay: 0` (`:26`). On a compact surface "above" is always another control, and with no delay it appears the moment the pointer passes.

- `koompi/island/IslandPageDots.qml:47-49`. The dots are the island's last row, so the tip sits on the row above. This is the "Timer" tip on Resume and Reset in the screenshot. Unchanged on `dev`.
- `island/pages/day/IslandIconButton.qml:30-33`, used by:
  - `media/MediaTransport.qml:20,65` (Previous, Next): above them is the seek bar and both times (`MediaTrack.qml:103-134`, 10px away).
  - `day/TodoRow.qml:73` (Delete): covers the task above.
  - `day/DayCalendar.qml:46,52,59` (today, month chevrons), `day/DayTiles.qml:73` (pencil), `day/DayTodo.qml:88` (Remove done): these sit in the page's top row, 10px under the bar. The tip cannot fit above; Qt either flips it below, onto the weekday row, the first tile or the first task, or clips it (unverified which).
  - `day/DayCalendar.qml:95` (Calendar link): covers the grid's last week.
- `island/pages/media/LyricsToggle.qml:44-46`: top row again.
- `bar/Workspaces.qml:275-278` ("New desk"): an in-window tip in a bar window `barHeight + screenRounding` tall (`Bar.qml:101`). It has no room above and little below, so it is clipped or lands on the bar (unverified). Founder's uncommitted file: not editable yet; the lead changes it to a `PopupToolTip` with the bar's edges after the founder commits.

`common/widgets/PopupToolTip.qml` is a real popup window, so it can leave the surface. Its default is `Edges.Top` (`:26`) and it has no delay at all (`:42`).
- `bar/SysTrayListRow.qml:160-163` sets no edges: the Pin and Menu tips open upward onto the pin and menu buttons of the row above (rows are 36px, `:30`).
- `bar/ScrollHint.qml:38-41` sets no edges: on a top bar "above" is off-screen and the compositor slides it back over the bar (unverified).
- Correct already: `BarPanelButton.qml:33-37`, `UpdateBadge.qml:52-56`, `ModeIndicators.qml:96-100`, `NetworkIndicator.qml:31-35`, `HyprlandXkbIndicator.qml:49-53`, `SysTrayItem.qml:152-157`, `island/IslandTab.qml:61-72`. They all point away from the bar.

Smallest fix:
- `IslandPageDots.qml:47`: a `PopupToolTip` with `anchorEdges: Edges.Bottom` (Top for a bottom bar), as `IslandTab.qml:64` does. It then sits under the island, outside it. Its input mask is empty (`PopupToolTip.qml:53-55`), so the island's hover-to-stay is not disturbed. Better still, remove the need: see improvement 1.
- `IslandIconButton.qml`: use `PopupToolTip`, add a `tipEdges` property, and drop the tip where the glyph says it: Previous, Next, the month chevrons, Delete. `Accessible.name: root.tip` (`:20`) stays, so pass the name separately from the visible tip.
- `PopupToolTip.qml` and `StyledToolTip.qml`: a dwell before showing (the island's own `IslandMetrics.hoverDwell` is 250 ms; 500 ms is usual for a tip). Make it a property and set it for bar and island users; `StyledToolTip` has about 30 users in settings, aiChat and the overlay, so its default should not move without the founder's word.
- `SysTrayListRow.qml:160`: `anchorEdges: Edges.Left`, so the tip covers the row's own name and never another row's buttons. `ScrollHint.qml:38`: the bar's edges expression, as `BarPanelButton.qml:35`.

The tip's own colours are the theme's: `StyledToolTipContent.qml:27,48` use `colTooltip` and `colOnTooltip`, which are `m3inverseSurface` and `m3inverseOnSurface` (`common/Appearance.qml:208-209`); that is the brown plate in the screenshot (fault 1). Give `StyledToolTipContent` two optional colours and let `PopupToolTip` fill them when its window has a scheme: fill `scheme.glass`, text `scheme.ink`, the menu hairline as border. Both tokens exist on `BarScheme` (`BarScheme.qml:23-24`) and hold contrast by construction. `IslandScheme` has neither; read them from `scheme.bar ?? scheme.own`. Waffle wraps these (`waffle/looks/WPopupToolTip.qml`, `waffle/bar/BarToolTip.qml`), so the defaults must stay as they are.

### 3. Tray menu is a theme card hanging off a glass list (fault 1, 3).

`bar/SysTrayMenu.qml:75` fills with `colLayer0`, `:78` borders with `colLayer0Border`, `:76` rounds at `windowRounding` (18) where every other bar surface uses `rounding.small` (12), `:58` adds a shadow, `:217` rules with full-strength `colSubtext`. Its entries use `RippleButton`'s defaults, `colLayer1Hover` and `colLayer1Active` (`common/widgets/RippleButton.qml:27,30`), and default `StyledText` and `MaterialSymbol` colours (`SysTrayMenu.qml:168-175,202-210`, `SysTrayMenuEntry.qml:85-88,110-123`). `SysTrayMenuEntry.qml:23` uses `m3outlineVariant` and `colLayer0`. It opens from `SysTrayList.qml:201` (beside a glass list) and from `SysTrayItem.qml:78` (straight off the bar).

Smallest fix: give `SysTrayMenu` a `scheme` (`BarScheme`) and a `fill` colour from its opener. `SysTrayList` already computes both (`:36`, `:39-48`). Then: background `fill`, radius `rounding.small`, the menu hairline, no shadow, rule `scheme.separator`, text and glyphs `scheme.fg`, hover `scheme.target.hover`, ripple `scheme.target.pressed`, separator `scheme.separator`. It is an xdg popup, not a layer; `rules.lua:160,180` blur popups of bar and quickshell layers, so glass should hold, but it needs a screenshot. `StyledRadioButton` (`SysTrayMenuEntry.qml:74`) is shared and theme-coloured; replace it here with a `MaterialSymbol` (`radio_button_checked` / `unchecked`) in `fg`, as the check mark at `:85` already is.

`SysTrayList.qml:39-48` and `GlobalMenuPopup.qml:48-57` each carry a copy of what `BarCutFill.qml:18-27` now does. Replacing both with `BarCutFill` also gives them its fade, which A listed as missing (`.work/reports/A-report.md:444`). `tests/test_bar_menu_glass.sh` asserts the tint numbers.

### 4. Filled accent buttons (fault 4).

- `island/pages/day/IslandPill.qml:18-20,27`: `primary` is a full `accent` plate with `onAccent` text. This is the purple Resume. Users: `timer/PomodoroView.qml:76`, `timer/StopwatchView.qml:42`, `media/MediaEmpty.qml:41`, `day/CalendarConnect.qml:70`. Fix in `IslandPill` alone: primary is `target.elementActive` with `fg` text in `Font.DemiBold`, hover `target.pressed`; secondary stays `target.element`. This is the design doc's "calm tiles" rule (`docs/design/bar-surfaces-2026-12.md:104`). It also fixes the detached island, where the pill is still exactly the screenshot's.
- `island/pages/media/MediaTransport.qml:38-40,50`: play and pause is a 42px `accent` disc (visible in `light-bright-media-c.png` and `dark-dark-media-c.png`). Same change: `elementActive` disc, `fg` glyph. It stays the one filled control, which is what the comment at `:10` asks.
- `bar/UpdatesPopup.qml:49-55`: "Update now" is a `colPrimary` plate with `colOnPrimary` text. `:62-66` "Check again" and `bar/WorkspaceHelp.qml:176-181` "Got it" are default `DialogButton`s, whose text is `colPrimary` (`common/widgets/DialogButton.qml:18,32`): text in the accent, eased by a `Behavior on color` (`:34`). `DialogButton.qml` is H's in the other branch, so do not edit it: pass `colText: scheme.fg`, `colBackground: scheme.target.element` (`elementActive` for "Update now"), `colBackgroundHover: scheme.target.elementActive`, `colRipple: scheme.target.pressed` at the three call sites. `tests/test_update_now_runs.sh` finds the button by `objectName`.

Accent uses in the island that are within the rule and should stay: the ring (`PomodoroView.qml:26`), seek bar (`SeekBar.qml:52,63`), page dot, check marks (`TileChooser.qml:65`, `LanguagePicker.qml:144`, `TodoRow.qml:46`, `LyricsCheck.qml:34`), today's disc (`MonthGrid.qml:91`, `WeekTile.qml:51`), selections. No text is drawn in the accent anywhere in `island/**`, and there is no `Behavior on color` in `island/`, `bar/` or `verticalBar/`.

### 5. WorkspaceHelp is its own copy of the theme card (fault 1).

`bar/WorkspaceHelp.qml:115` `m3surfaceContainer`, `:118` `colLayer0Border`, `:104` shadow, `:131,135` `colOnLayer1`, `:143,153,161,170` `colSubtext`, `:113-114` pads 20, `:123,126,150` space 6, 8, 6. `KeyboardKey` (`:157,165`) is shared and theme-coloured (`common/widgets/KeyboardKey.qml:28`). Fix as finding 1: `BarCutFill` fill, hairline, no shadow, `fg` and `subtext`, button as finding 4. Its namespace `quickshell:workspaceHelp` (`:71`) falls under the generic `quickshell:.*` rule (`rules.lua:182`, blur above 0.79 alpha), so use `quickshell:barMenu` here too. `tests/test_workspace_help_onscreen.sh:8` names the namespace.

### 6. Toggled bar buttons are a theme plate on the bar (fault 1).

`bar/BarPanelButton.qml:18,29-31`, `bar/UpdateBadge.qml:38-40,49`, `bar/AssistantButton.qml:32-34`, `bar/BarContent.qml:358` and `verticalBar/VerticalBarContent.qml:147` draw the open state as `colSecondaryContainer` with `m3onSecondaryContainer` text: a wallpaper-coloured pill on glass, and on flipped glass its contrast is not checked. Fix: `colBackgroundToggled: barScheme.target.elementActive`, hover the same, ripple `barScheme.target.pressed`, text and glyph `barScheme.fg` in both states. `BarPanelButton` covers the quick-settings, clock and bell buttons in both bars.

### 7. Theme-coloured graphics on the bar itself (fault 1). A deferred these.

`.work/reports/A-report.md:445` left them so that nothing moved at rest. They are the founder's fault 1 on the bar:
- `bar/Media.qml:40` wave in `colPrimary`, `:87` ring in `colOnSecondaryContainer`, `:100` glyph in `m3onSecondaryContainer`; `verticalBar/VerticalMedia.qml:53,66` the same.
- `bar/Resource.qml:38,53` and `verticalBar/Resource.qml:21,29`: `colOnSecondaryContainer`, `colError`.
- `bar/Pomodoro.qml:27`: `colTertiary` / `colPrimary`.
- `bar/AssistantButton.qml:80`: the ping dot in `colTertiary`.
- `bar/BatteryIndicator.qml:38,43`, `verticalBar/BatteryIndicator.qml:28,34`, `bar/ModeIndicators.qml:108,161`: `m3error`.
Map: rings and glyphs to `barScheme.fg`, anything "on" to `barScheme.accent`, warnings to `barScheme.error`. The flipped `accent` and `error` are built to hold 4.5:1 on the glass (`BarScheme.qml:57,61`); the raw theme colours are not. `tests/test_bar_contrast.sh` should gain these.

### 8. The global menu's selection is a hard-coded green plate (fault 1, 4).

`bar/GlobalMenuEntry.qml:26-28`: hover and keyboard selection fill `#34775e` / `#277858` with white text, and `:62` rules with literal black and white. It is not the wallpaper's colour, but it is a full colour plate on every hovered row, and the tray list next to it selects with `scheme.elementActive` (`SysTrayListRow.qml:37`). `WindowActionsMenu` is drawn by this file too. Fix: selection `scheme.elementActive`, text stays `scheme.fg` and `scheme.subtext`, rule `scheme.separator`. This is a taste call for the founder; the fix is three lines.

### 9. Island layout and spacing (fault 3), from B's crops.

- Stopwatch (`light-bright-stopwatch-c.png`, `dark-dark-timer-c.png`): `timer/StopwatchView.qml:27-28` centres the time and buttons in a box `TimerPage.qml:102` fixes at 8 em, while the lap list (`:55-58`) fills from the top. The first lap is at y 94, the time at y 134, the buttons end at y 180 and the dots are at y 222: three unrelated lines and 40px of dead space. Align both columns to the top (`Layout.alignment: Qt.AlignTop` at `:28`), or put the newest lap on the time's baseline.
- Lap rows wobble: `:82` and `:88` set `font.family` numbers without `font.variableAxes: Appearance.font.variableAxes.numbers` (line `:33` has it), and the index at `:74-78` has no fixed width. In the crop "3 00:01.58" starts at x 315 and "1 00:00.65" at x 313.
- Timer tabs: an unselected tab is a transparent pill with 10px padding (`TimerPage.qml:74-75,77`), so "Pomodoro" starts at x 198 and the time under it at x 188. Offset the tab row by `-Appearance.spacing.normal`, or draw the unselected tab with no side padding.
- Pomodoro (founder's screenshot; `timer/PomodoroView.qml` is laid out the same on `dev`): the page is at least 24 em wide (`TimerPage.qml:24`), the ring is 8 em (`:22`) and the text column about 150px, so the right fifth is empty and the content is left-heavy against centred dots. "Focus" is said twice (`:46` and `:67`). The button row is 5px under the second line (`:70`) with 5px between the pills (`:71`); once the pills are neutral, 10px above reads better.
- Media, lyrics beside (`light-bright-media-c.png`): the lyrics' source line sits at the column's foot (`media/LyricsColumn.qml:21-24,40`), 70px under the last lyric line. The transport is centred under the track (x 268, `MediaTrack.qml:138`) and the dots under the whole island (x 380). Left as is this is tolerable; the source line should follow the lines (`Layout.fillHeight: false` at `LyricsColumn.qml:24` when the lines are short).
- Day (`light-bright-day-c.png`): see improvement 3.
- The island's padding and gaps are on the ladder (`IslandMetrics.qml:23`, `DayPage.qml:41-42`). No fix needed there.

### 10. Detached, the island is still the screenshot (fault 1). A decision, not a bug.

With a vertical bar, a hidden bar or `cornerStyle 1` (`island/IslandWindow.qml:30`), `IslandShape.qml:19,48` fills with `colLayer0` and `colLayer0Border` and `IslandScheme.qml:17` hands out the theme's set, so the card is cream and the accent is the wallpaper's. The design doc settled this (`docs/design/bar-surfaces-2026-12.md:88`). The founder's ask reads as overruling it. The cheap answer: keep the detached shape and shadow, but fill with `BarCutFill`'s solid fallback and keep the neutral set. That is one line in `IslandScheme.qml:17` and two in `IslandShape.qml`.

### 11. Vertical bar

It shares `StyledPopup`, the popups, `BarPanelButton`, `AssistantButton`, `SysTray`, `ModeIndicators`, `WorkspaceHelp` and the tooltips, so findings 1 to 6 reach it through the shared files. Its own files are off the scheme entirely: `verticalBar/VerticalBarContent.qml:22,41,44,70,147,212,222`, `VerticalBar.qml:174,193`, `VerticalClockWidget.qml:11`, `BatteryIndicator.qml:13`. It has no glass, so this is consistent with itself; I would leave it out of this pass apart from the lines named in findings 6 and 7.

## Founder's uncommitted files

- `bar/WindowActionsMenu.qml`: no colours or layout of its own; `GlobalMenuPopup` draws it (`:178`). The uncommitted change only fixes the desk list at ten. Finding 8 reaches it without touching it.
- `bar/Workspaces.qml`: on the scheme already (`:195,219,308-311,325-328`). One fault, the "New desk" tip (`:275`, finding 2). The uncommitted change is a clamp at `:33`. Not editable yet.
- `settings/BarConfig.qml`: the uncommitted change is a slider limit (`:235`). If tooltips gain a dwell or the popups change, nothing here needs to move; `:289-291` is the click-to-show switch for `StyledPopup` and still applies.

## Other improvements, ranked

1. Name the island's pages instead of dotting them. `island/IslandPages.qml:17,22,27,32` already gives each page an icon that the dots never use (`IslandPageDots.qml:36-44`). Four glyphs in `subtext`, the current one in `fg` on an `elementActive` pill, need no tooltip at all, which removes the screenshot's fault at the root.
2. Tooltips wait before they show (`StyledToolTip.qml:26` `delay: 0`; `PopupToolTip.qml:42` none). A tip that appears in passing is most of why they feel in the way.
3. The Day page spends half its first column on a feature that is off: "Weather is off / Turn on / Sends your location to wttr.in" (`light-bright-day-c.png`), because `day/DayTiles.qml:13,36-50` treats only the battery as unusable. Skip weather until it is turned on, and offer it in the tile chooser. The "This week" tile also repeats the week the month grid shows 250px to its right.
4. The tray list's pin does not show its state: `bar/SysTrayListRow.qml:113-118` always draws an outline `push_pin` with the tip "Pin", while the menu says "Unpin" (`SysTrayMenu.qml:209`). Fill the glyph and draw it in `scheme.accent` when pinned (a graphic that is on), and say "Unpin".
5. One grammar for the bar's three menus. Rows are 30px in the global menu (`GlobalMenuEntry.qml:36`) and 36px in the tray list and tray menu (`SysTrayListRow.qml:30`, `SysTrayMenu.qml:184`); corners are 12 and 18; selection is green, `elementActive` and `colLayer1Hover`. Findings 3 and 8 bring them to one.
6. `bar/ResourcesPopup.qml:25,54,82` hard-codes "RAM", "Swap" and "CPU" outside `Translation.tr`, in a shell that ships 14 languages.
7. `bar/ClockWidgetPopup.qml:24-26` shows to-dos as one string with typed numbers and leading spaces, and repeats the Day page. With the island on, the clock's hover could do nothing, as `verticalBar/VerticalMedia.qml:73` already does for media.
8. `bar/SysTrayMenu.qml:214-220` always draws its rule, so a menu with no pin row (`:189`) opens with a line above its first entry.
9. Stopwatch and Pomodoro share a page but not a shape: one is a ring with text beside it, the other a bare number (`dark-dark-timer-c.png`). Drawing the stopwatch time at the ring's size in the same place would stop the page jumping between tabs.
10. `bar/AssistantButton.qml:37` toggles on press while every other bar button acts on click; a press that slides off cannot be cancelled.

## Proposed split, three jobs, disjoint files

`bar/BarScheme.qml`, `bar/BarCutFill.qml`, `common/widgets/DialogButton.qml`, `common/widgets/RippleButton.qml`, `sidebarRight/**`, `controlCenter/**`, `hypr/**` and the founder's three files are read-only for all three. Translation keys go to the lead.

**J1. Bar popups cut from the bar** (findings 1, 5, the popup buttons of 4)
- `koompi/bar/StyledPopup.qml`, `StyledPopupHeaderRow.qml`, `StyledPopupValueRow.qml`
- `koompi/bar/ClockWidgetPopup.qml`, `UpdatesPopup.qml`, `BatteryPopup.qml`, `ResourcesPopup.qml`, `AgentUsagePopup.qml`
- `koompi/bar/WorkspaceHelp.qml`
- `koompi/verticalBar/VerticalMedia.qml`
- `tests/test_popup_clamp.sh`, `tests/test_bar_keys.sh`, `tests/test_update_now_runs.sh`, `tests/test_workspace_help_onscreen.sh`; one new test for the popup's fill and text contrast

**J2. Menus and the bar's own buttons** (findings 3, 6, 7, 8; the two edge fixes of 2)
- `koompi/bar/SysTrayMenu.qml`, `SysTrayMenuEntry.qml`, `SysTrayList.qml`, `SysTrayListRow.qml`, `SysTrayItem.qml`
- `koompi/bar/GlobalMenuPopup.qml`, `GlobalMenuEntry.qml`
- `koompi/bar/BarPanelButton.qml`, `UpdateBadge.qml`, `AssistantButton.qml`, `BarContent.qml` (line 358 only)
- `koompi/bar/Media.qml`, `Resource.qml`, `Pomodoro.qml`, `BatteryIndicator.qml`, `ModeIndicators.qml`, `ScrollHint.qml`
- `koompi/verticalBar/Resource.qml`, `BatteryIndicator.qml`, `VerticalBarContent.qml` (line 147 only)
- `tests/test_bar_menu_glass.sh`, `tests/test_bar_contrast.sh`, `tests/test_tray_one_button.sh`, `tests/test_tray_icon_tint.sh`

**J3. Tooltips and the island's controls** (findings 2, 9, 10, the island half of 4; improvements 1 to 3 if wanted)
- `common/widgets/StyledToolTip.qml`, `StyledToolTipContent.qml`, `PopupToolTip.qml` (optional properties only, defaults unchanged)
- `koompi/island/**`
- `tests/test_island_*.sh`

J3's `PopupToolTip` reads the scheme from its own window, so J2's files need no tooltip colour change. After the founder commits, the lead makes the one-line tip change in `bar/Workspaces.qml:275`.
