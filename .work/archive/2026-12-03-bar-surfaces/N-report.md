# Job N report: tooltips, the island's page switch, buttons, page row and spacing

Worker: Opus, worktree `agent-a84f3869e6edc7b18`, branch `worktree-agent-a84f3869e6edc7b18`, base `335d98a8b`.
Scope: audit findings 2, 9, 10, the island half of 4, and improvements 1 to 3.

Commits on the branch (`git log --oneline 335d98a8b..HEAD`), newest first:

```
d4fa89f76 island: the tab's tip is its chord in words, Super+M, and no bind means no tip
a13b6eecf island: a page switch is one move on one progress, and the page row is the pages' glyphs
fc3fa96cb island: weather is skipped until it is on, and the tile chooser offers to turn it on
5ee738488 island: the lyrics' source line sits under the lines, not at the column's foot
efdb23134 island: the timer is one shape on both faces, centred, with tabular laps
dcbe12877 island: the primary pill and the play disc are neutral plates
418a06c5b island: tips hang out of the card, wait half a second, and take the island's colours
```

## What changed and why

### 1. Tips (finding 2, improvement 2)

Cause: the island's tips were in-window `StyledToolTip`s (Qt `ToolTip`) placed above their control with `delay: 0`. On the island, "above" is always another control. The base test reproduces the founder's screenshot exactly: `timer: the tip of Timer lies outside the card and meets no control (tip at 198,140 53x27, card 0,0 428x205; meets Start)`.

- `common/widgets/PopupToolTip.qml:18-23` adds three optional properties. `scheme` sets the surface's colours. `dwell` is 500 ms when a scheme is set and 0 otherwise. `outside` is the surface the tip points out of.
- `PopupToolTip.qml:32-46` holds the tip until it has rested for `dwell` (`rest` timer, `_rested`, `rearm()`).
- `PopupToolTip.qml:56-58` takes its colours from the scheme when one is set: `worstCase` fill, `fg` ink, `separator` hairline. Otherwise it falls back to the theme.
- `PopupToolTip.qml:61-78` defines `spot`, an item the width of the control that runs to the outside surface's far edge. With `outside` set, the popup anchors to `spot` (`:88`), so it opens beyond the card's edge, level with its control.
- `PopupToolTip.qml:83` is the Loader that waits for the rest.
- `common/widgets/StyledToolTipContent.qml:15-17` adds optional `fillColor`, `textColor` and `borderColor`. Their defaults are the old values. `:29-31` and `:54` use them. The border is drawn only when a colour is passed.
- Defaults are unchanged for every other user. The switch test puts up a plain `PopupToolTip` on a bare host. It passes on base and on the branch: `PASS a tip with no scheme is as before: up within 100 ms, #e6e1e1 under #313030`. The bar's own PopupToolTips (`BarPanelButton`, `NetworkIndicator`, `SysTrayItem`, ...) set no scheme, so they are untouched. Waffle's wrappers are untouched as well.
- `island/IslandTip.qml` (new) is a PopupToolTip with the island's scheme, `outside: tipSurface` (the card, `IslandWindow.qml:43`), and Bottom edges (Top under a bottom bar). `IslandScheme.qml:28` adds `worstCase`, read from the bar's scheme or the theme like its other colours.
- Users:
  - `IslandTab.qml:58` (the tab's shortcut tip; see 7)
  - `pages/day/IslandIconButton.qml:34`
  - `pages/media/LyricsToggle.qml:46`
- A glyph that says what it does gets no tip, only a name (`IslandIconButton.name`, `Accessible.name`):
  - Previous and Next: `MediaTransport.qml:25,70`
  - Previous and Next month: `DayCalendar.qml:56,62`
  - Delete: `TodoRow.qml:79`
- The page row has no tip (see 6).
- `IslandWindow.qml:232-236`: the card's HoverHandler (which sets `windowHovered`) moved from the z 100 layer over the card onto the card itself. On the layer, it took the hover from every control in the card, so no button lit on hover and no tip ever came up. This happened in the headless test and under a real virtual pointer in nested Hyprland (the shots from batch 3 show the pencil with neither a plate nor a tip). On base, with the layer hidden, the same synthetic move hovers the control. On the card, the watcher is hovered whenever anything in it is, and the tab's "hover reached the window" check in `test_island_bar_surface.sh` still holds. The PointHandler stays on the layer, because it must see every press first.
- `IslandIconButton.qml:18` and `LyricsToggle.qml:22` set `hoverEnabled: true`, as the page dots always did. Otherwise a Control's hover follows the platform theme's hover hint. This setting stops a tip from depending on that hint.

### 2. Neutral plates (finding 4, island half)

- `pages/day/IslandPill.qml:19-31`: the primary pill is the `elementActive` plate, with `pressed` on hover, and the `fg` label in the title weight. It was the accent plate with `onAccent`. This covers Start, Resume, Connect, Look up online, and the empty page's Open.
- `pages/media/MediaTransport.qml:39-41,51`: the play disc is `elementActive` with `pressed`, and its glyph is `fg`.
- The accent stays on graphics that are on: the ring, the seek bar, today's disc, the check marks, the selection.

### 3. Timer layout (finding 9)

- `IslandMetrics.qml:29-31` sets `timerRing` and `timerColumn`, one shape for both faces.
- `pages/timer/PomodoroView.qml:21,33-57`: the ring, then a column beside it, and the pair is centred. Times use tabular figures (`"tnum": 1`, `:37`).
- `pages/timer/StopwatchView.qml`: the time sits in the same ring as the pomodoro's (`:32`). The laps and buttons sit in the column inside the ring's height (`:52-59`). All times use tabular figures (`:17`).
- `pages/TimerPage.qml:23`: the page is as wide as its column, and the faces are one shape, so switching faces does not resize the card. The tabs are centred (`:60`) and the faces too (`:98,102`).
- New subtitle `"%1 min, then a %2 min break"` replaces `"Focus %1 min, break %2 min"`.

### 4. Lyrics source line (finding 9)

- `pages/media/LyricsColumn.qml:39-60`: the timed lines keep their own height. The source row takes the slack (`Layout.fillHeight: Lyrics.synced`, `:44`), and its words fill the row with their text at the top (`:50-51`). The words must fill as well: otherwise the row can grow no taller than they are, and the layout splits the rest between the lines and the row (the first try left the words 19 px down instead of 29). The words now sit one spacing step under the lines, not at the column's foot. The column's implicit height is unchanged, so no dead band appears.

### 5. Weather (improvement 3)

- `pages/day/DayTiles.qml:49-52`: `usable()` skips weather while `bar.weather.enable` is off, the same way it skips a missing battery, and the next tile fills its place.
- `:54-58`: `offer()` returns what turning weather on sends.
- `:60-62`: picking weather in the chooser turns it on.
- `pages/day/TileChooser.qml:33-35`: a row with an offer is enabled. Its note line is at `:66-75` and the "Turn on" word at `:76-84`. `open` (`:35`) is a plain flag rather than the item's `enabled`. The item's `enabled` flips while the row is being torn down, after `root` has gone; the first version logged twelve `TypeError`s in `island_shell`, and this fixes them.
- `pages/day/WeatherTile.qml`: the off branch is removed (`day-weather-off`, "Weather is off", its pill). The label is now `now.item?.place ?? "Weather"` (`:19`).

### 6. The page switch and the page row (finding 10, improvement 1)

Diagnosis, sent to the lead before the fix:
- The stack recentred on the new page at once, so the old page jumped sideways (108 px Ask to Timer, 160 px Day to Timer) and was cut while it faded.
- The dots jumped to the new page's foot.
- Three clocks ran at once: elementResize for the size, elementMoveFast for the fades and elementMoveSmall for the dot.
- The window got its room a frame or more after the card began to grow.
- The wallpaper band under the island moved on its own.

The fix:
- `island/IslandResize.qml` (new, 108 lines) is one `progress`, running from the drawn size to the target on `Appearance.animation.elementResize`.
  - `weight(id)` reads every page's fade and every page-row mark off the same progress (`:52-57`). A new switch mid-move starts from what is drawn (`restart()`, `:60-75`).
  - `roomWidth` and `roomHeight` (`:41-42`) are the window's room: the largest of the from size, the to size, the target and the hold size. The window grows before the move and shrinks after it.
  - The move waits for that room (`go()` with `hasRoom()`, `:77-82`).
  - With Reduce Motion (`still`), a growing side snaps when the move starts and a shrinking side when it ends. Only the fades run, on `elementMoveFast`, 100 ms (`:30-31,44-49`).
- `IslandWindow.qml:72-81` wires it up: `hasRoom: () => win.roomy` is a callback, not a binding. A binding loops, because `roomy` is read while the window sizes itself. `onRoomyChanged` now also calls `resize.go()` (`:168-171`).
  - `holdWidth/holdHeight` keep room for the largest page while the face is open, so a switch starts on the frame it is asked for.
  - The window's implicit size is `roomWidth/roomHeight` (`:147-148`). The input mask is still the card.
  - The BarCutFill band follows `resize.goalHeight` (`:92`), so the tint moves once, on the frame the card starts.
  - The stack is centred on the window's centre line (`middle`, `:325`) and clips at the page row. The row rides `content.height - pad - rowH` (`:338`).
- `IslandPageStack.qml:13-16,31-32,91-98`: each page is placed on its own, centred on `middle` and `inset` from the edge the island hangs from (`fromFoot` for a bottom bar). Opacity is `motion.weight(id)` with no Behavior. `widest/tallest` feed the hold size.
- `IslandPageDots.qml` (rewritten): each mark is the page's own glyph (`MaterialSymbol`, `IslandMetrics.markIcon`).
  - The current mark sits on an `elementActive` plate whose opacity is the mark's weight (`:49-50`). The glyph goes from `subtext` to `fg` on the same weight (`:58`).
  - Hover shows the `element` plate. A click calls `switchTo`. `Accessible.name` is the page's title. There is no tooltip.
- `IslandMetrics.qml:24-27`: `markIcon`, `markHeight` and `markWidth` replace `dot`, `dotBar` and `dotTarget`.
- There is no scroll path between pages, as the lead allowed.

### 7. The tab's tip: "Super+M", not "Island · □+M" (founder, added mid-job)

Cause: `IslandTab.chord()` passed `Config.options.cheatsheet.superKey` as the label for Super. Its default (`Config.qml:454`) is the private-use glyph U+100000 (bytes F4 80 80 80). Only the cheatsheet's keycap font draws it; the tip's font has no such character, so it showed a square. The tip also said "Island · " in front of the chord.

- `IslandTab.qml:27-28`: every key is named in words through `CheatsheetBinds.keyLabel(name)` with no overrides, so Super stays "Super". The repo's bind (`keybinds.lua:67`, `SUPER + M`) reads "Super+M".
- `IslandTab.qml:58-64`: the tip's text is the chord alone. `extraVisibleCondition: tip.text.length > 0`: with no bind there is no tip (it used to say "Island").
- The `qs.modules.common` import is removed, because `Config` and `Translation` were its only users there.
- The grep the lead asked for (`superKey`, `keyLabel` in `modules/koompi/island` and the three tooltip files) finds only this one. Other users of `superKey` outside my files: `services/CommandTree.qml:90` (the launcher's command caps), `bar/WorkspaceHelp.qml:25,158`, `firstrun/FirstRunGuide.qml:12-39` and `settings/QuickConfig.qml:171`. The last three draw it in a `KeyboardKey` keycap, as the cheatsheet does. I did not check whether `CommandTree`'s caps use a font that has the glyph. `tests/test_search_blended.sh:107` expects the glyph there.
- Test, `tests/test_island_bar_surface.sh`:
  - `:679-683`: reads the island's bind from `hyprland/keybinds.lua` and fails if there is none.
  - `:469-473` `repoBinds()`: gives it to the shell the way hyprctl reports a Lua bind.
  - `:475-485` `privateUse()`: lists any code point in U+E000-F8FF or U+F0000 and above.
  - `:502`: the chord is `^Super\+M$`.
  - Under the real pointer after the dwell: the tip's text is `^Super\+M$`, holds no private-use code point, and is shown.
  - `:520`: with the bind gone and the pointer still on the tab, the text is empty and the tip is not shown.

## `git diff --stat 335d98a8b..HEAD | tail -1`

```
 27 files changed, 1142 insertions(+), 203 deletions(-)
```

## None of the founder's nine files is in the diff

`git diff --name-only 335d98a8b..HEAD` lists 27 paths. All of them are under `modules/common/widgets/` (the two tooltip files), `modules/koompi/island/` or `tests/test_island_*.sh`:

```
dots/.config/quickshell/koompi/modules/common/widgets/PopupToolTip.qml
dots/.config/quickshell/koompi/modules/common/widgets/StyledToolTipContent.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandMetrics.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandPageDots.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandPageStack.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandResize.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandScheme.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandTab.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandTip.qml
dots/.config/quickshell/koompi/modules/koompi/island/IslandWindow.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/TimerPage.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/DayCalendar.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/DayTiles.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/IslandIconButton.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/IslandPill.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/TileChooser.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/TodoRow.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/day/WeatherTile.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/media/LyricsColumn.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/media/LyricsToggle.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/media/MediaTransport.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/timer/PomodoroView.qml
dots/.config/quickshell/koompi/modules/koompi/island/pages/timer/StopwatchView.qml
tests/test_island_bar_surface.sh
tests/test_island_day.sh
tests/test_island_lyrics.sh
tests/test_island_page_switch.sh
```

None of the nine is listed: `docs/manual/03-desks.md`, `docs/navigation.md`, `dots/.config/hypr/hyprland/lib/init.lua`, `dots/.config/hypr/hyprland/variables.lua`, `modules/koompi/bar/WindowActionsMenu.qml`, `modules/koompi/bar/Workspaces.qml`, `modules/settings/BarConfig.qml`, `modules/waffle/taskView/TaskViewContent.qml`, `tests/test_desk_walk_bounded.sh`. Nothing under `translations/` is in the diff either.

## Tests: failing before, passing after

The base runs copy the branch's test into a copy of base `335d98a8b` and run it there (`basefail.sh`).

Logs:
- after the change: `/home/userx/.tmp/N-handoff/after4/`, plus `after5/` (lyrics, media and bar_surface on the final code, the tab tip's before run, and the tab shots);
- base: `after4/base_*.log`, plus `base3/` for the day test;
- the first full run: `after3/`.

**`tests/test_island_page_switch.sh`** (new; switch, tips, plates, page row, timer layout)

- Base: exit 1, 194 FAIL and 188 PASS. Besides the switch failures listed under Motion:

```
FAIL no control in the island sits on an accent plate (38 looked at; on the accent: media-play, lyrics-lookup, media-open, timer-pomodoro-toggle, timer-stopwatch-toggle)
FAIL the page row is the pages' own glyphs:
FAIL the pomodoro sits in the middle of its page: 0 px left of the ring, 92 right of its text
FAIL the timer's tabs are over its middle: 81 of 384
FAIL the stopwatch's time is in the pomodoro's ring, in its place
FAIL the stopwatch's 5 times are in tabular figures; not: 00:00.80, 00:00.60, +00:00.30, 00:00.30, +00:00.30
FAIL the laps and the buttons sit beside the ring, inside its height
FAIL timer: the tip of Timer: the pointer over its control hovers it
INFO timer: the tip of Timer: the move did not hover it (hovered: nothing; window false; with the card's hover layer hidden: true); asked for by its condition
FAIL timer: the tip of Timer waits before it shows
FAIL timer: the tip of Timer lies outside the card and meets no control (tip at 198,140 53x27, card 0,0 428x205; meets Start)
FAIL day: the tip of Choose tiles: the pointer over its control hovers it
FAIL day: the tip of Choose tiles waits before it shows
FAIL day: the tip of Choose tiles lies outside the card and meets no control (tip at 187,47 88x27, card 0,0 748x296)
PASS a tip with no scheme is as before: up within 100 ms, #e6e1e1 under #313030
```

- After: exit 0, 327 PASS. Tail:

```
PASS a tip with no scheme is as before: up within 100 ms, #e6e1e1 under #313030
PASS no control in the island sits on an accent plate (37 looked at)
PASS the page row is the pages' own glyphs: music_note today timer chat_bubble
PASS the pomodoro sits in the middle of its page: 0 px left of the ring, 0 right of its text
PASS the timer's tabs are over its middle: 168 of 336
PASS the stopwatch's time is in the pomodoro's ring, in its place (0,37,128,128 against 0,37,128,128)
PASS switching the timer's face does not resize the page: 336x165 and 336x165
PASS the stopwatch's 5 times are in tabular figures
PASS the laps and the buttons sit beside the ring, inside its height (0 laps outside, buttons end -27 px past the ring)
PASS day: the tip of Choose tiles: the pointer over its control hovers it
PASS day: the tip of Choose tiles waits before it shows
PASS day: the tip of Choose tiles lies outside the card and meets no control (tip at 178,307 108x37, card 0,0 748x307)
PASS tips put up and measured: 1
PROBE DONE 0
ok   island page switch: every pair both ways, by the page row and the keys, one move on one progress inside 200 ms (each side a snap and the fades inside 100 with Reduce Motion), nothing cut or moved, the row on the card's edge, 0.2 alpha; a tip with no scheme as before; no accent plate or words, the row the pages' glyphs, the timer one shape with tabular laps; the pointer reaches the card's controls, and every island tip waits and lies outside the card, on no control
```

- A synthetic move does not hover a control on base, so the probe then asks for the tip by its own condition. That still measures where the tip lands and whether it waits, and it is how base shows the founder's "Timer over Start".

**`tests/test_island_day.sh`** (weather)

- Base (`base3/base-island_day.log`), exit 1:

```
FAIL weather is off: the key's weather is passed over: got 'weather,week', wanted 'week,focus'
FAIL and the tile chooser offers to turn it on, saying what it sends: got 'true undefined', wanted 'true Sends your location to wttr.in'
FAIL an unknown name is passed over: got 'moon,weather', wanted 'moon,week'
FAIL is passed over like an unknown name: got 'weather,moon', wanted 'moon,week'
```

- After, exit 0:

```
PASS weather is off: the key's weather is passed over
PASS and the tile chooser offers to turn it on, saying what it sends
PASS weather put in the key while off
PASS is passed over like an unknown name
ok   island day: tasks in order, tick and add, focus by argument, weather off, tiles by key, event days, Space starts the timer, one peek and the notification, nothing fetched
```

**`tests/test_island_lyrics.sh`** (the source line)

- Base (`after4/base_lyrics.log`), exit 1:

```
FAIL the switcher makes the player taller than the lines, and the source line stays one step under them: got 'taller 29 px under', wanted 'taller under'
```

- After: exit 0, on the final code (`after5/island_lyrics.log`, 42 s):

```
PASS the source line names the file
PASS and sits under the lines, not at the column's foot
PASS the switcher makes the player taller than the lines, and the source line stays one step under them
PASS needs_consent: one compact row under the player, the page keeps its width
...
ok   island lyrics: subscribed only while the page shows, configure on subscribe, after an outage and a restart, the column beside the player with lines[index] lit, a slide or a swap, a click seeks, Not timed, L hides it, none for another player, one lookup only on a press, Always look up, not_found, offline and Try again, enable off, nothing fetched
```

**The other island tests** (`after4/`), all exit 0:
- `island_media` (exit 0 again on the final code, in `after5/`)
- `island_shell`
- `island_peek`
- `island_ask`

`island_bar_surface`: covers the tab's tip (section 7) and was re-run on the final code.

- Before (`after5/base_bar_surface.log`): the branch's test in a copy of HEAD before the tab fix (`a13b6eecf`), exit 1. The only failures are the three new checks:

```
PASS the tab's chord is the bind's: 􀀀+M
FAIL the repo's bind (SUPER + M) in words: 􀀀+M
FAIL hover: the tooltip is the repo bind's chord alone, in words, no private-use glyph: "Island · 􀀀+M" holds U+100000, shown true
FAIL no bind, no tip, under the pointer: "Island", shown true
PROBE DONE 3
```

- After (`after5/island_bar_surface.log`), exit 0, 104 PASS:

```
PASS the tab's chord is the bind's: Super+M
PASS a new bind, a new chord: Super+I
PASS a classic bind's chord: Super+K
PASS the repo's bind (SUPER + M) in words: Super+M
INFO hover trace 50:7/true 100:7/true ... 850:7/true
PASS hover: the tooltip is the repo bind's chord alone, in words, no private-use glyph: "Super+M", shown true
PASS hover does not open it: rest
PASS no bind, no tip, under the pointer: "", shown false
...
PROBE DONE 0
ok   island on the bar: a tab at rest (its size, its input region, the bar's text, a tooltip that is the bind's chord in words and none with no bind, a click opens and closes), one shape from the tab and back, the bar's one fade inside 200 ms (100 with Reduce Motion) at 0.2 alpha or more, the morph on the reveal's role (none with Reduce Motion), Ask's label fade inside 200 ms (100), the upper half under a bottom bar, no tab detached or with island.tab off
```

- In batch 4 this test failed only on the known teardown warning, `@services/BarSurface.qml[54:5]: Unable to assign [undefined] to QString`. That warning comes from job A's code, and B and M reported it too. It did not come up in this run.

**Also run:**
- `test_motion.sh` and `test_file_length.sh`: exit 0 (`after3/`).

  ```
  ok   probe: every role inside the budget, ...
  ok: 1058 files under cap, 29 allow-listed and not grown
  ```

- `test_translation_keys.sh`: exit 1, on the one new key only (see Strings).
- The full suite: not run (see the last section).

## Motion proofs

### Proof one: the probe (`tests/test_island_page_switch.sh`, `PROBE_TRACE=1`)

The probe is a FrameAnimation sampler in the real island. It records every frame of every pair both ways: Ask/Timer by `Ctrl+Tab` and `Ctrl+Shift+Tab`, and then every ordered pair of the four pages by a click on the page row. It repeats all of it with Reduce Motion. On every frame it records the drawn card size, the window, each page's opacity and position, the row and the marks. It asserts:
- the card goes one way;
- the window holds the card on every frame;
- each page stays where it is on screen;
- the card cuts a page only as far as it has faded;
- the row rides the card's lower edge;
- the fill alpha stays at or above 0.2;
- size, both fades and both marks start on one frame and land on one;
- one progress (the widest gap between them);
- the landing is within budget.

With Reduce Motion it also asserts that each side snaps within one frame and that the fades land within 100 ms.

Final code (`/home/userx/.tmp/N-handoff/after4/page_switch.log`): 26 switches. 14 are by the row and the keys, landing 158 to 183 ms after the last still frame. The other 12 are with Reduce Motion, landing 69 to 100 ms. Every switch shows "the widest gap 0.000". No switch logs a start delay: the hold room has the window ready, so each starts on the frame it is asked. For example:

```
PASS day to ask by the page row: size, fade out day, fade in ask, mark day, mark ask start on one frame and land on one (size 2..12; fade out day 2..12; fade in ask 2..12; mark day 2..12; mark ask 2..12)
PASS day to ask by the page row: one progress, the widest gap 0.000 (size 0.951 against fade out day 0.951 at frame 7)
PASS day to ask by the page row: landed 167 ms after its last still frame, budget 200 ms and one frame (17 ms)
PASS Ask to Timer by Ctrl+Shift+Tab: landed 183 ms after its last still frame, budget 200 ms and one frame (17 ms)
PASS Timer to Ask by Ctrl+Tab: landed 176 ms after its last still frame, budget 200 ms and one frame (17 ms)
PASS media to timer by the page row: landed 178 ms after its last still frame, budget 200 ms and one frame (17 ms)
PASS Reduce Motion: day to ask by the page row: the width takes no frame (8..8)
PASS Reduce Motion: day to ask by the page row: the height takes no frame (8..8)
PASS Reduce Motion: day to ask by the page row: landed 85 ms after its last still frame, budget 100 ms and one frame (17 ms)
PASS Reduce Motion: ask to day by the page row: the width takes no frame (1..1)
PASS Reduce Motion: ask to day by the page row: landed 90 ms after its last still frame, budget 100 ms and one frame (17 ms)
```

With Reduce Motion, a shrinking card snaps on its last frame (8..8, after the fades) and a growing one on its first (1..1, before them).

In the trace below, each page's pair is (screen x from the window's centre line, x in the card). The screen x holds still while the card closes around the page:

```
TRACE day to ask by the page row | 0:0ms 724.0x307.0 win 748x322 day@1.00(-352,10) ask@0.00(-300,62) row 297 m 1.00/0.00
  1:13ms 724.0x307.0 win 748x322 day@1.00(-352,10) ask@0.00(-300,62) row 297 m 1.00/0.00
  2:29ms 717.3x293.6 win 748x322 day@0.94(-352,7) ask@0.06(-300,59) row 284 m 0.94/0.06
  3:46ms 684.1x227.2 win 748x322 day@0.62(-352,-10) ask@0.38(-300,42) row 217 m 0.62/0.38
  4:63ms 643.6x146.3 win 748x322 day@0.23(-352,-30) ask@0.77(-300,22) row 136 m 0.23/0.77
  7:113ms 625.1x109.3 win 748x322 day@0.05(-352,-39) ask@0.95(-300,13) row 99 m 0.05/0.95
  9:146ms 621.8x102.6 win 748x322 day@0.02(-352,-41) ask@0.98(-300,11) ...
```

The trace shows the same value on every channel at every frame. The window stays 748x322 while the card shrinks, and shrinks once the move is done.

Base `335d98a8b` fails 126 switch verdicts. The whole base run has 172 FAILs and 191 PASSes. Examples:

```
FAIL timer to day by the page row: each page stays where it is on the screen; timer at frame 1 moved -160.0,0.0; ...
FAIL timer to ask by the page row: each page stays where it is on the screen; timer at frame 1 moved -108.0,0.0; ...
FAIL timer to day by the page row: one progress, the widest gap 0.386
FAIL timer to day by the page row: the page row rides the card's lower edge, not at frame 1
FAIL Timer to Ask by Ctrl+Tab: its window holds the card on every frame, not at frame 2
FAIL Reduce Motion: media to timer by the page row: its window holds the card on every frame, not at frame 1 (card 428x205 at 16,0 in 460x119)
FAIL Reduce Motion: media to day by the page row: one progress, the widest gap 1.000 (fade out media 0.000 against mark media 1.000 at frame 1)
```

### Proof two: the frames (nested Hyprland, `hyprshot.sh`, 1280x720)

The island opens as `Super+O` does. Then, for each of Ask to Timer, Timer to Ask, Ask to Day, Day to Timer, Timer to Media and Media to Ask, an `ipc island page` call is sent 40 ms after a logged start, and six `shot`s are taken as fast as grim goes, plus one at rest a second later.

The spacing is real, from the PNGs' write times. The ms counts from the logged start minus 40; the `qs ipc call` process start adds an unknown delay before the switch begins.

```
a2t: 0@11ms 1@54ms +42 2@118ms +63 3@180ms +61 4@229ms +48 5@279ms +49 rest@1351ms +1071
t2a: 0@16ms 1@67ms +50 2@126ms +58 3@199ms +72 4@262ms +62 5@329ms +66 rest@1402ms +1072
a2d: 0@16ms 1@58ms +41 2@108ms +49 3@183ms +74 4@291ms +107 5@381ms +89 rest@1475ms +1093
d2t: 0@47ms 1@139ms +91 2@187ms +47 3@241ms +53 4@291ms +49 5@337ms +45 rest@1399ms +1061
t2m: 0@12ms 1@58ms +45 2@105ms +46 3@166ms +60 4@223ms +56 5@270ms +46 rest@1337ms +1066
m2a: 0@12ms 1@87ms +74 2@157ms +69 3@243ms +85 4@317ms +73 5@364ms +46 rest@1424ms +1059
```

The harness takes frames 40 to 107 ms apart. A 200 ms switch therefore gets one to three frames in the middle. The probe carries the timing; the frames show "no jump before, no leftover after".

What I saw (strips: `/home/userx/.tmp/N-handoff/strip-after3-<seq>-a.png` and `-b.png`):

- **Ask to Timer.**
  - Frames 0 and 1: Ask at rest.
  - Frame 2 (118 ms): the card is still Ask's width and a little taller. "Ask anything" is dimmed but in the same place. The ring and the Pomodoro/Stopwatch tabs show faintly in the middle. The page row sits on the card's lower edge.
  - Frame 3 (180 ms): the timer is almost fully in. The card is still slightly wider than its end, with a faint trace of Ask's "Tokenra" at the right.
  - Frames 4, 5 and rest are the same final timer card. Nothing is left over, and no page jumped sideways.
- **Day to Timer.**
  - Frame 0: the day page.
  - Frame 1 (139 ms): the day page is fading in place ("Nothing left to do" at the same x as frame 0). The timer shows faintly in the middle, and the card is still about the day's size.
  - Frame 2 (187 ms): the card is near the timer's size. Faint "To-do" and "Decemb" fragments are cut at its edges, at a low alpha.
  - Frame 3 (241 ms) onward: final.
- **Base strips** for the same sequences (`/home/userx/.tmp/N-handoff/strip-base-<seq>.png`, from the start of this job) show the old page jump sideways on the first frame of the switch, and the dots jump to the new foot.

## Screenshots

The nested Hyprland runs with `hyprshot.sh`. The output really is 1280x720 (Hyprland 0.57 ignores the size asked).

- Wallpapers are generated with `magick` (bright `#ececec`-ish and dark).
- Light is a matugen `colors.json` seeded into a scratch copy of the config (`/home/userx/.tmp/N-handoff/lighttree`), with `shell.qml` touched to reload it.
- Khmer comes from a `language.ui km_KH` config and a fixture `km_KH.json` for the timer and day strings.
- "Solid" is the same session with kitty against the bar. "Detached" is `bar.cornerStyle 1`.
- An IPC open does not give the island the keyboard. A virtual-pointer click on the card's blank corner holds it, and then the timer keys reach it (`wl_virtual_click.py`).
- The pencil's tip is put up by a virtual pointer (`wl_virtual_pointer.py`) resting on the pencil.

Files are under `/home/userx/.tmp/N-handoff/shots4/{dark,light}/`, with island crops in `shots4/crops/`. These are from the final code (batch 4). Batch 3 (`shots3/`) had the hover watcher still on the layer: the pencil showed neither a plate nor a tip, though the pointer rested on it. I read every crop in full.

- **dark-bright** (flipped glass: a bright wallpaper in dark mode):
  - **Timer:** the paused pomodoro.
    - The ring and a column beside it, centred in the card, with the tabs over the middle.
    - Resume is the primary pill, on the neutral `elementActive` plate in DemiBold. Reset is the lighter `element` plate. Neither is the accent.
    - The plan line reads "25 min, then a 5 min break".
    - The page row has the four glyphs, the timer's on a plate. It sits one small step under the ring, with no dead band.
  - **Stopwatch:** the time `00:01.85` is in the same ring, in tabular figures. Two laps (`2 00:01.43 +00:00.62`, `1 00:00.81 +00:00.81`) and Resume/Reset are in the column beside it, inside the ring's height. The card is the same size as the pomodoro's.
  - **Day:** the weather tile is gone (weather is off), so the tiles are "This week" and "Focus today". The to-do list, the month and Connect follow. Connect is a neutral pill.
  - **Media** (nothing playing) and **Ask:** the row is centred under each card.
  - **Tab:** the star tab under the bar.
- **dark-dark, light-dark, light-bright:** the same layout. The light cards are light, with dark ink and grey plates. Every plate is neutral. The accent appears only on the ring, today's disc and the stopwatch's tick.
- **solid** (kitty against the bar): the island is the opaque theme surface, `#161515`.
- **detached** (`bar.cornerStyle 1`): the island is a card one gap under the bar on the theme's surface (`#161515` in dark), with the same neutral plates and no accent plate or accent words. The language had stayed Khmer after the Khmer step, so this case doubles as a Khmer check.
- **Khmer** (km-timer, km-stopwatch, km-day, and the detached and solid timers): ប៉ូម៉ូដូរ៉ូ / នាឡិកាបញ្ឈប់ fit their pills, with nothing cut above or below the subscripts at 4x zoom. "ជុំទី 1 ក្នុងចំណោម 4" and "25 នាទី រួចសម្រាក 5 នាទី" fit on one line. បន្ត and កំណត់ឡើងវិញ fit their pills. The day's Khmer titles and add field are whole. "0 min" and "Start a lap on the Timer page" stay English because the fixture lacks them.
- **qs.qslog** of both runs: no `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign` or `is not a type`.

Contrast, read off the pixels (ground beside the words; ink = the glyph pixel farthest from it in luminance; WCAG ratio; `contrast.py`):

| shot | title on fill | subtext on fill | primary pill | pill | current mark | other mark | time in ring |
|---|---|---|---|---|---|---|---|
| dark-bright | 9.7 | 7.0 | 6.4 | 8.2 | 6.4 | 7.1 | 10.0 |
| dark-dark | 14.3 | 10.1 | 9.6 | 12.3 | 9.6 | 10.2 | 14.5 |
| light-bright | 15.9 | 9.2 | 11.4 | 13.7 | 11.4 | 9.1 | 15.7 |
| light-dark | 13.2 | 7.6 | 9.5 | 11.5 | 9.6 | 7.6 | 13.0 |
| detached | 14.1 | 9.9 | 9.3 | 12.0 | 9.3 | 9.9 | 14.1 |
| solid | 14.1 | 9.9 | 9.3 | 12.0 | 9.3 | 9.9 | 14.1 |
| km | 9.8 | 6.9 | 6.4 | 8.1 | 6.4 | 7.0 | 10.0 |

The lowest is 6.4:1: `fg` on the `elementActive` plate on flipped glass. The tip:

- **dark-bright, dark-dark and detached:** `#e6e1e1` on `#2d3732`, 9.5:1.
- **light-bright and light-dark:** `#171d1e` on `#dddfe2`, 12.8:1.

The tip (`*-day-tip.png`) is the pencil's "Choose tiles", put up by the virtual pointer resting on the pencil. The pencil shows its hover plate. The tip opens just under the card's lower edge, level with the pencil (x 455-541, y 353-376 at 1280x720), over the wallpaper and not over any island control. It is drawn in the island's colours with a hairline, not the brown theme plate.

- **Detached:** the tip is Khmer, ជ្រើសរើសប្លុក. It fits its plate at 4x zoom. Its fill is the theme scheme's `worstCase` (`#2d3732` on this wallpaper), not the card's `#161515`, because it lies over the wallpaper.

**The tab's tip** (section 7): `after5/tab-after/{bright,dark}-tab-tip.png`, with zoomed crops in `after5/crop-after-{bright,dark}.png`.
- A virtual pointer rests on the star tab (640,46) for 1.5 s. On the bright wallpaper (flipped glass) and on the dark one, the tip under the tab reads "Super+M" in the tip's font, with no square and no "Island". It sits on the island's plate with its hairline.
- The run's qs log has no `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign` or `is not a type`.
- Before: the founder's screenshot (`/home/userx/Pictures/Screenshots/2026-12-04/screenshot-2026-12-04_22.40.59.png`, "Island · □+M").
  - My own before run (`after5/tab-before/`) is blank. The shell did not load from a `git archive` of HEAD, because the archive lacks `modules/common/widgets/shapes` ("module qs.modules.common.widgets.shapes is not installed").
  - The test's before run shows the same text the founder saw.

## Strings

- Added: `"%1 min, then a %2 min break"` (`PomodoroView.qml`). `test_translation_keys.sh` fails only on this key (`FAIL: 1 Translation.tr literal(s) have no key in en_US.json: "%1 min, then a %2 min break"`). I may not edit `translations/`, so the lead runs `manage-translations.sh update`.
- No longer used anywhere in the shell: `"Focus %1 min, break %2 min"`, `"Weather is off"` and `"Island · %1"` (the tab's tip, section 7). `"Island"` is not orphaned: `settings/interface/IslandSection.qml:8,14` still uses it.
- Moved, not new: `"Sends your location to wttr.in"`, `"Sends your city to wttr.in"` and `"Turn on"`. They moved from `WeatherTile.qml` to `DayTiles.qml` and `TileChooser.qml`.
- Method: every `Translation.tr("...")` literal under `dots/.config/quickshell/koompi`, compared between base and the branch with `comm`.

## The `bar/Workspaces.qml:275` edit (founder's file; for the lead once it is committed)

Replace

```qml
                StyledToolTip {
                    extraVisibleCondition: button.isNew
                    text: Translation.tr("New desk")
                }
```

with

```qml
                PopupToolTip {
                    extraVisibleCondition: button.isNew
                    text: Translation.tr("New desk")
                    scheme: root.barScheme
                    anchorEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top
                }
```

- `root.barScheme` already exists at `Workspaces.qml:19`. The edge expression is `BarPanelButton.qml:35`'s. With a scheme set, the tip waits 500 ms and takes the bar's colours.
- The workspace `Button` uses the default hover. If "New desk" never shows on the live desktop, add `hoverEnabled: true` to the Button at `:255`, as section 1 explains.
- The bar's other PopupToolTips can opt in to the same look and dwell with `scheme: root.QsWindow.window?.barScheme`: `BarPanelButton`, `UpdateBadge`, `ModeIndicators`, `NetworkIndicator`, `HyprlandXkbIndicator`, `SysTrayItem`, `SysTrayListRow`, `ScrollHint`. I left them as they are: they are outside my files and outside this job's island scope. The audit's `SysTrayListRow`/`ScrollHint` edge fixes are also outside my files.

## The paragraph for `docs/navigation.md`

These replace or extend lines 54, 70 and 73 of the island paragraph:

> Open, it shows one page and under it the page row: each page's own glyph, the current one on a plate, one per page that has something to show; a click on a glyph switches to that page. A switch is one move: the card goes to the new page's size while the old page fades where it stands and the new one fades in, on one progress inside 200 ms; with Reduce Motion the size snaps (a growing side first, a shrinking side last) and the fades take 100 ms. A tooltip in the island waits half a second and opens outside the card, under it (above it under a bottom bar), level with its control; a glyph that says what it does has no tooltip.

Line 70, after "the pencil swaps them":

> weather shows only once it is on (`bar.weather.enable`); off, it is passed over, and the pencil's list offers it with what it sends, turning it on when picked

Line 73: "in the order the dots show them" becomes "in the order the page row shows them".

## Doc paragraphs I could not edit (not my files)

- **`docs/manual/05-the-strip-along-the-top.md`**, after line 36:
  > Under the page is a row of the pages' icons, the one you are on on a plate; click one to go there. Weather joins the two tiles only once it is on: the pencil lists it with what it sends, and picking it turns it on.
- **`docs/design/bar-surfaces-2026-12.md:87`**: the band runs to `IslandResize.goalHeight`, the size the card is going to, from the frame the move starts. It is no longer the stack's `targetHeight`. Before a move the band is the drawn size, so it still moves once per page.
- **`docs/design/island-2026-11.md:61`**: "Page dots: 4x4 at 45 % white, the current one a 15x4 bar." becomes "The page row: each page's glyph at the normal size; the current one fg on the elementActive plate, the rest subtext."
- **`docs/design/island-2026-11.md:168`**: the page-dots row now reads "each page's glyph in a pointer-sized mark; the current one on the elementActive plate; a click switches; no tooltip (the glyph says it)".
- **`docs/design/island-2026-11.md:52`**: "A row of dots at the bottom marks the page; small chevrons at the sides change it" is out of date (there are no chevrons), and "dots" becomes "the page row".

## What I could not do, and open points

- **I did not run the full suite.** The dispatch says the lead runs it on the land branch. I ran the eight island tests, `test_motion.sh`, `test_file_length.sh` and `test_translation_keys.sh` (tails above).
- **`test_translation_keys.sh` fails on the one new key** (`"%1 min, then a %2 min break"`). `translations/` is not mine to edit, so the lead runs `manage-translations.sh update`.
- **Hover in the island, beyond my files.**
  - The card's HoverHandler sat on the z 100 layer over the card. Under this machine's Qt it took the hover from every control in the card, in the headless test and under a real (virtual) pointer in nested Hyprland. The logs warn that quickshell was built against Qt 6.12.0 and the system now has 6.12.1. On base, the switch test proves the layer is the cause. For the dots, a move over a control hovers nothing (`hovered: nothing`); with the layer hidden, the same move hovers it (`with the card's hover layer hidden: true`). On the branch, `PASS day: the tip of Choose tiles: the pointer over its control hovers it`.
  - I moved the watcher onto the card (`IslandWindow.qml`). I did not look at the live island to see whether the running session shows the same thing; I am not allowed to.
  - The same pattern (a hover watcher on a full-size layer over controls) may exist elsewhere in the shell. I did not audit outside `island/`.
- **The tips test measures one island tip:** the pencil's "Choose tiles" on the Day page. The tab's tip is covered by `test_island_bar_surface.sh`. The lyrics toggle's tip only exists with timed lyrics, which the switch test's pages do not have. Previous, Next, the chevrons and Delete have no tip now.
- **The lyrics test's first "under" check passes on base too.** With one player, the column has no slack. The failing-before check is the new two-player one (base: `taller 29 px under`).
- **No scroll path between pages** (allowed by the lead).
- **Frames.** Grim takes frames 40 to 107 ms apart, so a 200 ms switch gets one to three frames in the middle. The probe carries the timing.
- **Not my files, left for the lead:**
  - the `Workspaces.qml:275` edit (above);
  - the bar's other PopupToolTips opting in to a scheme;
  - the audit's `SysTrayListRow` and `ScrollHint` edge fixes;
  - the cheatsheet's Super glyph outside the cheatsheet: `services/CommandTree.qml:90` gives it to the launcher's command caps (and `tests/test_search_blended.sh:107` expects it there). `bar/WorkspaceHelp.qml`, `firstrun/FirstRunGuide.qml` and `settings/QuickConfig.qml` draw it in a `KeyboardKey`. I did not look at whether those keycaps use a font that has U+100000;
  - `IslandOptions`' default `widgets: ["weather", "week"]`. That default now shows week and focus until weather is turned on, which is what improvement 3 asks; changing the default is the founder's call.
- **Accent graphics that stay** under the rule: the ring, the seek bar, today's disc (month and week), event dots, check marks, the selection, and the stopwatch's tick.
- **Open question:** the "This week" tile repeats the month beside it. Is it worth its place as a default?
- **The detached tip shot** (`detached-day-tip`) put the pointer 12 px lower than on the attached card, to follow the card's offset.
- **Temp dirs.** I deleted the ones my failing runs kept, one exact path at a time: `tmp.HQcRnkHvSr`, `tmp.iMK70fOi1h`, `tmp.mOxIWASrtL`, `tmp.mxz0TEMR6S`, `tmp.n3mZZjX3TP` (and earlier `tmp.Bd1Q04PwkF`, `tmp.PLUPaf0RFQ`, `tmp.V2VOnwRdrp`). Batch 4 kept `tmp.HqX45yNLqB` (bar_surface) and `tmp.ucovd08GRb` (base switch); I deleted both. Batch 5's base bar_surface run kept `tmp.xo3cGRzAYq`, and I deleted it too. Its other runs kept nothing.
