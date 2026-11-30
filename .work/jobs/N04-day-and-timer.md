# N04: Day and Timer pages; the right panel gives up its cards and drawer pages

Design: `docs/design/island-2026-11.md` sections 4.4, 4.7 (Day, Timer), 4.8 (timer peek), and the widgets, to-do, calendar and pomodoro rows of 6 and 7. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 2. Depends on: N01 merged. Runs beside N03 (QML) and N05 (Rust); no shared file.

## Goal

The day lives in the island: two glance tiles, the to-do list and the month on one page, and the pomodoro and stopwatch on another.
The right panel becomes quick settings and notifications only: its four cards and its Calendar, To Do and Timer drawer pages are gone. `Super+Alt+C`, `D` and `T` open the island's pages.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- new `modules/koompi/island/pages/DayPage.qml`, `pages/TimerPage.qml`, and their parts in `pages/day/**` and `pages/timer/**`
- `modules/koompi/sidebarRight/SidebarRightContent.qml`, `SidebarRight.qml`
- `modules/koompi/sidebarRight/glance/**` (delete), `calendar/**`, `todo/**`, `pomodoro/**` (move under the island pages, or delete what the pages do not use)
- `modules/koompi/bar/Pomodoro.qml`, `bar/PomodoroPopup.qml` (delete), `bar/Bar.qml` (the popup list and its comment only)
- `modules/koompi/tour/steps.js`: the right-panel step only

Elsewhere:

- `dots/.config/hypr/hyprland/keybinds.lua`: lines 63 to 66 only (the comment and the three `SUPER + ALT` binds). Replace in place; the file may not grow.
- `dots/.config/hypr/hyprland/keybinds_shell_extra.lua`: the bar popup list
- `docs/navigation.md`: the Today role and paragraph, the right panel's Entry points row, the bar popups row, the Keyboard map rows for `Super+Alt+C/D/T`. The main checkout has uncommitted edits in the Workspaces section; leave that section alone.
- `docs/manual/05-the-strip-along-the-top.md`
- `tests/test_sidebar_drawer_binds.sh`, `tests/test_notification_center.sh`, `tests/test_bar_keys.sh`, new `tests/test_island_day.sh`

Not yours: `SidebarDrawer.qml` (the Display, Now Playing, Battery and Edit pages still use it), `controlCenter/**` (the Now Playing row is N06's), `bar/BarContent.qml`, `bar/ClockWidgetPopup.qml`, `bar/weather/**`, `Config.qml`, `IslandOptions.qml` (`island.widgets` exists), the services (`Todo`, `TimerService`, `Weather`, `GoogleCalendar`), `modules/waffle/**` (it has its own `CalendarWidget`).

## Lead's corrections (2026-11-30, read these first; they override the text below)

- Read the contract's section "The island as N01 built it". Page roots are `pages/DayPage.qml` and `pages/TimerPage.qml` with parts in `pages/day/` and `pages/timer/`; arguments come over IPC as `pageWith day calendar`; the readable property is `current`, not `page`.
- From the bar (`Pomodoro.qml`'s click) open the page with `GlobalStates.islandPageRequested("timer", screen)`. Raise the phase-end peek with `GlobalStates.islandPeekRequested({ id: "timer", icon, text, progress: -1, duration: 0 })` from a `Connections` on `TimerService` in a file you own that always exists (`bar/Pomodoro.qml`; pages are built lazily). The bar is one per screen, so send it from one of them only. You do not own `Island.qml` or `peek/**` (N03 does, this wave).
- The attached island is now filled with the bar's colour (`colBarBackground`, commit `45c0e4a66`). Design the pages for that surface: no grey card inside it.
- `.work/tools/kwinshot.py` now reads QImage format 16; you do not need a scratch copy.

## Evidence (at `6e2a427cd`)

- `SidebarRightContent.qml:184-196`: `UpNextCard`, `WeatherCard`, `TodoCard`, `TimerCard`; `:221-232`: the `calendarPage`, `todoPage`, `timerPage` components; `titles` names seven drawer pages.
- `SidebarRight.qml:253-266`: shortcuts `sidebarRightCalendar`, `sidebarRightTodo`, `sidebarRightTimer`; IPC `drawer(page)`.
- `keybinds.lua:64-66` bind them. `tests/test_sidebar_drawer_binds.sh` asserts the pages and the binds. `tests/test_notification_center.sh:185` asserts the card order `w-upnext,w-weather,w-todo,w-timer`.
- `bar/Bar.qml:280`: popups `1 agent usage  2 battery  3 pomodoro  4 clock`; `keybinds_shell_extra.lua` carries the same list; `tests/test_bar_keys.sh` counts nine described chords.
- `services/TimerService.qml:66` already sends a notification when a pomodoro phase ends.
- `Weather` is off unless `bar.weather.enable`; `GoogleCalendar.connected` is false until an iCal link is pasted.

## Do

1. **Day page** (`pages/DayPage.qml`, parts in `pages/day/`; about 680x260, three columns; one column stacked under another when `maxWidth` is under about 640).
   - **Tiles.** Two tiles from `Config.options.island.widgets`. Build five: `weather` (place, condition in words, now, high and low; off: "Weather is off" and a "Turn on" button that says the city goes to wttr.in), `week` (the seven days with today marked, the count of tasks left, the next event), `focus` (focus minutes completed today from `TimerService`; if the service keeps no history, count from this session and say so in the report rather than adding storage), `battery` (percent, charging or time left; absent on a machine with no battery), `moon` (phase name and percent lit, computed locally from the date). An edit button on the tile row swaps which two show and writes the config key. An unknown name in the key is skipped.
   - **To-do.** "N of M done today" when there are any, the unfinished items with a checkbox each (first five, the rest scroll), a field to add one. Enter adds. A done item is struck through and checked, not only recoloured. Reuse `Todo`'s functions; move what is useful from `sidebarRight/todo/`.
   - **Calendar.** The month grid from `sidebarRight/calendar/`, today marked, days with events dotted, previous and next month. Selecting a day lists its events under the grid. Not connected: one muted line, "No calendar connected", and the existing connect panel one click away.
   - `opened("calendar")` focuses the grid, `opened("todo")` focuses the add field. `initialFocusItem` is the add field.
2. **Timer page** (`pages/TimerPage.qml`, parts in `pages/timer/`). The pomodoro and stopwatch from `sidebarRight/pomodoro/`, moved, restyled to the island's surface (no second card inside the card). `Space` starts or pauses the one in view.
3. **Chip.** `bar/Pomodoro.qml` keeps showing while a lap runs. Its click opens the Timer page through the island; its own hover popup is deleted (N01's `IslandChip` already opens the page on hover). Bar popups become `1 agent usage  2 battery  3 clock`: update `Bar.qml`, `keybinds_shell_extra.lua` and `test_bar_keys.sh` together, and check the vertical bar's popup numbering still matches.
4. **Peek.** When a pomodoro phase ends and the island is at rest, `Island.peek` shows "Break" or "Focus" with the phase length. The notification `TimerService` sends stays.
5. **Right panel.** Remove the four cards and their import, the three page components, their `titles` entries, the three shortcuts, and the `calendar`, `todo`, `timer` cases of the drawer. `drawer("calendar")` over IPC now does nothing and says so in the return value or the log, once. The panel keeps: header, quick settings, notifications, System group, and the Display, Now Playing, Battery and Edit pages.
6. **Keys.** `keybinds.lua:64-66` point at `quickshell:islandCalendar`, `islandTodo`, `islandTimer`, with descriptions `"Shell: Island - calendar"`, `"Shell: Island - to-do list"`, `"Shell: Island - timer"`. Rewrite the comment on line 63 in one line.
7. **Docs.** `docs/navigation.md`: Today is quick settings and notifications; the cards paragraph and the drawer-page sentence go; the keyboard map and Entry points rows change; bar popups are three. `tour/steps.js`: the right-panel step no longer mentions what moved. Manual page 05 the same.

## Deletes

- `sidebarRight/glance/` (6 files)
- the Calendar, To Do and Timer drawer pages, shortcuts `sidebarRightCalendar`, `sidebarRightTodo`, `sidebarRightTimer`
- `bar/PomodoroPopup.qml`, bar popup 3
- whatever under `sidebarRight/{calendar,todo,pomodoro}/` the island pages do not import after the move
- no config key; no migration

Grep every deleted type and shortcut name across the repo, `tests/` and `docs/` included.

## Tests to add (fail on `dev` first)

`tests/test_island_day.sh`, headless, with a seeded to-do file, a fixture `.ics` served from a file and `bar.weather.enable` false:

- `ipc island page day`: the page is shown; the to-do column lists the seeded unfinished items in order; checking the first marks it done in `Todo.list`;
- typing a task and Enter adds it;
- `ipc island pageWith day calendar` puts focus in the grid, `pageWith day todo` in the add field;
- the weather tile shows the "off" state and nothing was fetched (the test's `curl` shim was never called);
- `island.widgets` set to `["moon", "battery"]` shows those two; an unknown name is skipped without an error;
- `ipc island page timer`, then Space: `TimerService.pomodoroRunning` is true;
- static: the right panel has no `w-upnext`, `w-weather`, `w-todo`, `w-timer` objects and no `calendarPage`; `keybinds.lua` binds the three chords to island shortcuts.

Update: `test_sidebar_drawer_binds.sh` (the remaining pages and no `SUPER + ALT + C/D/T` on the right panel), `test_notification_center.sh` (the card-order check becomes "no cards"), `test_bar_keys.sh` (three popups).

## Acceptance (the lead re-runs these)

- `test_island_day.sh` passes and fails on the wave-1 tree; the three updated tests pass; `test_control_center.sh`, `test_pinned_panel_focus.sh`, `test_notification_read_state.sh`, `test_lazy_surfaces.sh`, `test_file_length.sh`, `test_motion.sh` pass.
- `grep -rn 'UpNextCard\|TodoCard\|TimerCard\|GlanceCard\|sidebarRightCalendar\|sidebarRightTodo\|sidebarRightTimer\|PomodoroPopup' dots docs tests` finds nothing outside this campaign's design doc.
- `SidebarRightContent.qml` is shorter than its 352 lines.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/N04-hypr 1920x1200`, dark and light, with seeded tasks and events:

- `day`: three columns, aligned on one baseline grid, two tiles, tasks, the month with today marked and two dotted days;
- `day-empty`: no tasks, no calendar, weather off; each column says what to do next in a few words;
- `day-khmer`: a Khmer task and event title; nothing clips;
- `timer`: the Timer page, a lap running; the chip shows in the bar to the right of the workspaces;
- `right-panel`: `ipc:sidebarRight open`; quick settings and notifications, no cards.

`shellshot.sh ... 1366x768`: `day` fits and its columns have stacked or narrowed without clipping.

## Out of scope

To-do items with times and reminders. World clock, countdown, prayer, water. The clock's own popup. The bar's weather widget. The mis-decoded place name in `Weather` (it is in `~/.config/koompi/TODO.md`); say if you see it in a shot.
