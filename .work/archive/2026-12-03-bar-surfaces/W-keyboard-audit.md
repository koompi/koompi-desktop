# Job W: what the pointer reaches and the keyboard does not

Read-only audit of `land-bar-surfaces` at `e8263472e` ("docs: the island's page keys are written as keys inside it…"), fast-forwarded in the W worktree. No repo file changed, nothing committed, no live session touched.
Out of scope as briefed: the bar's flush menus (job U) and the app launcher card under the left logo (job V). The left logo is audited as it is on this commit: it opens the assistant window.

Paths are relative to `dots/.config/quickshell/koompi/` unless they start with `dots/`, `docs/` or `tests/`. `kb:` is `dots/.config/hypr/hyprland/keybinds.lua`.

How each finding was established:
- **read in code**: the line was read in this worktree. Four parallel read-only passes covered Settings, the assistant window, the right panel, and Search/Overview/Launchpad/wallpaper/cheatsheet/tour/welcome. The lead's agent re-read the load-bearing lines of each pass; the bar, the island, the peek, session, lock, polkit, region tools, OSK, snap, monitors, GlobalShortcuts and the doc it read itself.
- **seen in a nested run**: a probe in a nested Hyprland in a headless KWin, queued through `heavy.sh`, with real keys from a virtual keyboard (section 7). It settles the questions every surface shares: does focus go back, does Enter press a button, does Tab type a tab, does a compositor bind fire while a shell layer holds the keys.

Qt facts that apply everywhere:
- `RippleButton` (`modules/common/widgets/RippleButton.qml:11`) is a Controls `Button`. Qt 6 gives it StrongFocus, so Tab reaches it.
- The shell runs the Basic style (`shell.qml:3`) under the qt6ct platform theme (`dots/.config/hypr/hyprland/env.lua:31`). Under those settings a Button presses on Space and **not on Return or keypad Enter** (seen in a nested run).
- A Controls `TextArea` **types a tab for Tab and for Shift+Tab** and keeps the focus (seen in a nested run). Any TextArea without its own Tab handler is a keyboard trap.
- `downAction`, `releaseAction`, `altAction` and `middleClickAction` run only from its MouseArea (`RippleButton.qml:61-90`), so a button wired only through them does nothing from the keyboard.

---

## 1. The surfaces

"Focus back" means focus returns to the window that had it when the surface closes. No surface's QML restores focus, and none needs to.
In the nested run, an overlay layer surface took the keyboard when it mapped, and on unmap the keys went back to the window that had them, not to the window under the pointer (`follow_mouse = 1`, as shipped). That held for `OnDemand`, for `Exclusive`, and for `OnDemand` under a `HyprlandFocusGrab`; for a toplevel it held on close.
Every keyboard-taking surface here is one of those kinds, so "focus back" below rests on that run. Not tested: a layer that switches from `None` to `OnDemand` without remapping (the bar menus, the pinned right panel). The run used generic surfaces of the same kinds, not the shell's own (section 7).

| Surface | Open chord | Reachable inside | Focus visible | Closes by key, focus back |
| --- | --- | --- | --- | --- |
| Bar, every item | none: the bar takes no keyboard except while a global or window menu is open (`modules/koompi/bar/Bar.qml:96-98`) | each item has a chord elsewhere, except the global menu, the tray and the first-run hint (table 1a) | n/a: nothing in it takes focus | n/a |
| Island | `Super+M`, `Super+Alt+C`, `Super+Alt+D`, `Super+Alt+T`, `Super+O` (kb:58-60, 66, `keybinds_island.lua:5`) | gaps: Ask and Translate buttons, lyric lines (table 1b) | partly: play, seek bar, month grid and text fields only | Escape (`island/IslandWindow.qml:96-97`); focus back (layer) |
| Island hover-open | rest on a chip 250 ms | no keys at all while not held (`IslandWindow.qml:131`); `Super+M` is the keyboard door | n/a | leaves on its own |
| Notification peek | arrives on its own | act `Super+Alt+,`, dismiss `Super+,`, all `Super+Shift+,` (`keybinds_shell_extra.lua:16-21`); a click on a notice with no action opens the panel, the key does nothing then (`services/Notifications.qml:319-326`) | n/a | yes |
| Right panel | `Super+N` (kb:56); pages only by IPC `controlCenter module <x>` | gaps: Enter, Wi-Fi and Bluetooth lists, notification groups, body links, `--exec`, pinned (table 1c) | yes on tiles, sliders, rows and notices (`CcFocusRing`); no on clipped rows, under a page, after a clear | Escape folds a list or page first, then closes (`sidebarRight/SidebarRight.qml:172-178`); not when pinned (`:30-33`) |
| Search | `Super` release (kb:33); `Super+V`, `Super+.` (kb:45-46) | gaps: the selected row's action buttons; Up past the first row; a single row | rows: yes; Lens and SongRec: no; hover also reads as selected | Escape (Quick Look first) (`overview/SearchPanel.qml:119-124`); focus back |
| Overview grid | `Super+Tab` (kb:44) | gaps: move a window to a desk (drag only), close a window (middle-click only), no window cursor | yes (desk frame, filter match) | Escape clears the filter, then closes (`overview/OverviewWidget.qml:147-151`); focus back |
| Launchpad | **none**: gesture only, by decision; `launchpadToggle` registered and unbound (`launchpad/Launchpad.qml:83-90`) | yes, from its search field (`LaunchpadContent.qml:256-303`) | yes | Escape clears, then closes; focus back |
| Assistant window | `Super+A` (kb:47); inside: `Ctrl+1..5`, `Ctrl+Tab`, `Ctrl+PgUp/PgDn`, `Ctrl+B`, `Ctrl+N` (`intelligence/IntelligenceContent.qml:85-111`) | gaps: Tab loop, code blocks trap Tab, approval cards, edits cannot be saved, lists do not follow focus (table 1d) | partly: thread rows, tool rows and source rows only | Escape, except after a visit to Threads or Memory, and from the slash popup it closes the whole window and loses the draft; focus back |
| aiControl pill | appears while the assistant drives | Stop `Super+Shift+Escape` (`keybinds_ai.lua:8`); Pause/Resume pointer only (`aiControl/AiControl.qml:134-143`) | n/a (no keyboard) | n/a |
| Settings | `Super+I` (kb:414); Search `#page` rows | gaps on every page (table 1e) | partly: segmented groups and text fields only | **no Escape**; `Super+I` or `Super+Q`; focus back (toplevel) |
| Session menu | `Ctrl+Alt+Delete` (kb:67) | yes: arrows, Enter, countdown keys (`sessionScreen/SessionScreen.qml:99-125`, `SessionCountdown.qml:42-54`) | yes (raised and round, `SessionActionButton.qml:16-20`) | Escape; focus back |
| Lock screen | `Super+L`, idle | password yes; Suspend, Shut down, Restart **no** (focus is pulled back to the field every second and on every key, `lock/LockSurface.qml:83-89, 125-137`); keyboard layout **cannot be switched** (`Super+Space` is not `locked`, kb:86-87) | field yes; buttons no | unlock only |
| Polkit dialog | appears on request | yes: field focused, Enter OK, Escape cancel (`polkit/PolkitContent.qml:13-27, 79-100`) | OK/Cancel: no (`DialogButton` without `scheme`) | Escape; focus back |
| Wallpaper picker | `Ctrl+Super+T` (kb:89) | mostly, through its own keys (`WallpaperSelectorContent.qml:60-110`); gaps: first Tab types into the filter, Enter on a button applies the wallpaper, AddressBar buttons | grid yes; buttons no | Escape; focus back |
| Cheatsheet | `Super+/` (kb:61) | gaps: only the first match runs, no key scroll, ~118 dead Element tiles in the Tab order | the Enter row yes; close and tab buttons no | Escape clears, then closes; focus back |
| Tour | `Shift+Super+/` (kb:64) | Right, Left, Escape; **Enter does not advance**; the Launchpad step takes the keyboard (`Launchpad.qml:36-37` Exclusive vs `tour/Tour.qml:90-91` OnDemand) | no | Escape; focus back |
| Welcome guide | `Shift+Super+Alt+/` (kb:72) | Tab reaches its controls; no scroll to focus | partly | **no Escape**; `Super+Q` |
| Region selector (snip, OCR, Lens, record) | `Print`, `Super+Shift+S/X/A/R` | Escape only; the region is drawn by drag; Full screen button by Tab+Space, unmarked (`regionSelector/OptionsToolbar.qml:29-36`) | no | Escape (`RegionSelection.qml:326-330`) |
| Screen translator | `Super+Shift+T` | Tab and Space; Escape | no | Escape |
| On-screen keyboard | `Super+K` (kb:65), Search command | by design a pointer keyboard; its pin is pointer only and its Escape handler is dead (keyboard focus commented out, `onScreenKeyboard/OnScreenKeyboard.qml:56, 84-87`) | n/a | `Super+K` |
| Snap and tiling | `Super+drag` only for halves and quarters (`snapPreview/SnapPreview.qml`) | `Super+Shift+arrows` moves, `Super+D` maximizes; **no key snaps a floating window to a half or a quarter** | n/a | n/a |
| Per-monitor | no chord of its own | `Super+arrows` and `Super+Shift+arrows` cross monitor edges; no chord moves a desk to another monitor (and no pointer path either) | n/a | n/a |
| Screensaver | idle, Search command | any key closes it | n/a | yes |

### 1a. The bar, item by item

| Item | Pointer action | Keyboard equivalent | Status |
| --- | --- | --- | --- |
| desks (`bar/Workspaces.qml:271`, wheel `:139-148`, back button `:150-158`; right-click `bar/BarContent.qml:190-199`) | focus desk, walk, scratchpad, overview | `Super+1..0`, `Ctrl+Super+Left/Right`, `Super+PgUp/PgDn`, `Super+S`, `Super+Tab` | covered |
| window identity (`bar/ActiveWindow.qml:136-144`) | window actions menu | menu: none, by decision; every entry has its chord (`bar/WindowActionsMenu.qml:44-107`) | covered per action |
| global menu titles (`bar/GlobalMenu.qml:395-398`) | open the app's menu | **none**; inside an open menu arrows, Enter and Escape work (`:305-334`) | **gap** |
| media chip (`bar/Media.qml:72-87`) | Now Playing; middle play/pause; back/forward skip | `Super+M` while something plays; `Super+Shift+P/B/N`; media keys | covered (`islandMedia` is unbound, `island/Island.qml:303-307`) |
| timer chip (`bar/Pomodoro.qml:41-49`) | Timer page; with `island.enable` off, start/pause | `Super+Alt+T`; island off: **none** (`Island.qml:86-87` refuses) | gap (island off only) |
| tray button (`bar/SysTray.qml:168-176`) | open the tray list | **none** | **gap** |
| tray list rows (`bar/SysTrayList.qml:141-160`, `SysTrayListRow.qml:52-58, 115-137`) | activate; right-click menu; Pin; Menu | Up/Down/Enter/Escape once open; Pin, Menu, right-click: **none** | **gap** |
| a tray app's menu (`bar/SysTrayMenu.qml:12`, `SysTrayMenuEntry.qml:12`) | pick an entry | **none**: a PopupWindow with no key handling and no grab; the list returns false for every key while it is open (`SysTrayList.qml:149-150`) | **gap** |
| pinned tray icons (`bar/SysTrayItem.qml:53-66`) | activate; menu | **none** | **gap** |
| mode lights (`bar/ModeIndicators.qml:108-157`) | stop recording; sound list; unmute mic; keep awake off; DND off; stop dictation | `Ctrl+Alt+R` or `Super+Shift+Alt+R` stop a recording (`scripts/videos/record.sh:49-51`, undocumented); `Super+N`; `Super+Alt+M`; Search "Keep awake", "Do not disturb"; the Kiri chord | covered |
| update glyph and popup (`bar/UpdateBadge.qml:44`, `UpdatesPopup.qml:57, 71`; popup takes no keys, `StyledPopup.qml:104`) | popup, Update now, Check again, middle-click recheck | Search "Install updates", "Check for updates" (`services/commandTree/Entries.qml`) | covered via Search |
| input source (`bar/HyprlandXkbIndicator.qml:47`) | next layout | `Super+Space` | covered |
| Wi-Fi, battery (`bar/NetworkIndicator.qml:29`, `BatteryIndicator.qml:27`) | panel on that list or page | `Super+N`, then the arrows | covered, two steps |
| clock (`bar/BarContent.qml:312-316`) | right panel | `Super+N` | covered |
| left logo (`bar/AssistantButton.qml:40-42`) | assistant window | `Super+A` | covered |
| half logo mark (`island/IslandTab.qml:55`) | island | `Super+M` (its tip names it) | covered |
| first-run workspace hint (`bar/WorkspaceHelp.qml:110`) | dismiss | **none** | gap (first run only) |
| wheel strips (`bar/BarContent.qml:114-131, 246-263`) | brightness, volume | brightness and volume keys, `Super+Shift+M` | covered |

### 1b. The island, every button

The island takes keys only while held open: `OnDemand` (`IslandWindow.qml:131`).
Inside: Escape closes, `Ctrl+1..4` pick, `Ctrl+Tab` steps, Left/Right step outside a text field (`IslandWindow.qml:93-108`). Pages not on show are disabled, so Tab stays on the page (`IslandPageStack.qml:93`).

| Page | Control | Keys | Focus mark |
| --- | --- | --- | --- |
| Now Playing | previous, next (`pages/media/MediaTransport.qml:21, 66`) | Tab, Space; also `P`, `N` (`pages/MediaPage.qml:61-76`) | no (`IslandIconButton`) |
| | play (`MediaTransport.qml:31`) | Tab, Space; page key Space | yes (`:55-62`) |
| | seek bar (`media/SeekBar.qml:24-28`) | Tab, Left/Right 5 s | yes (`:18, 64`) |
| | player tabs (`media/PlayerSwitcher.qml:19-34`), lyrics toggle (`media/LyricsToggle.qml`), "Look up online" / "Always look up" (`media/LyricsAsk.qml:54-68`), "Open <player>" (`media/MediaEmpty.qml:37-43`) | Tab, Space; `L` toggles lyrics | no |
| | a lyric line (`media/LyricsLines.qml:88-92`) | **pointer only** (the seek bar covers seeking) | n/a |
| Day | tile pencil, tile chooser rows, "Remove done tasks", Undo, previous/next month, back to today, Connect, calendar link, CalendarConnect pills (`pages/day/DayTiles.qml:83`, `TileChooser.qml:28`, `DayTodo.qml:88, 96`, `DayCalendar.qml:46-100`, `CalendarConnect.qml:65-81`) | Tab, Space | no (`IslandIconButton`, `IslandPill`) |
| | to-do field (`DayTodo.qml:139-152`), month grid (`MonthGrid.qml:30-50`: arrows, PgUp/PgDn, Home) | keys | yes |
| | a to-do's tick and remove (`TodoRow.qml:23-33, 73-81`) | Tab, Space | weak: the remove cross appears on focus |
| Timer | tabs (`pages/TimerPage.qml:66-82`, NoFocus) | PgUp/PgDn instead (`:46`) | n/a |
| | start/pause, reset, lap (`timer/PomodoroView.qml:82-91`, `StopwatchView.qml:114-123`) | Tab, Space; page keys Space, `R`, `L` (`TimerPage.qml:37-50`) | no |
| Ask | field (`pages/ask/AskView.qml:109-121`) | Enter sends; plain Tab turns to Translate (`AskPage.qml:38-46`) | caret |
| | Copy answer, New chat, Open in window, Open Settings (`AskView.qml:258, 264, 269, 143`) | **pointer only**: `AskButton` is NoFocus (`ask/AskButton.qml:20`) | n/a |
| Translate | source and target language (`ask/TranslateView.qml:130, 155`), swap (`:149`), copy result (`:272`) | **pointer only** (NoFocus); the language picker itself takes Up/Down/Enter/Escape once open (`ask/LanguagePicker.qml:56-80`) | n/a |
| | Translate (`:330`), back to Ask (`:165`) | Enter, Tab | n/a |

`Ctrl+N` counts the marks on show, not fixed pages (`IslandWindow.qml:102-104`). With nothing playing, `Ctrl+1` is Day and `Ctrl+4` does nothing. The marks' tips say so, but no doc does.

### 1c. The right panel, part by part

Source: the right-panel pass, checked against `NotificationGroup.qml:70-80`, `SidebarRight.qml:100-104`, `CcWifiPage.qml:33-35` and `NotificationItem.qml:225-230`.

| Part | Keys | Focus mark |
| --- | --- | --- |
| tiles, switch discs, More, Brightness/Volume, Battery row (`controlCenter/CcMainPage.qml`, `CcRow.qml:101-131`, `CcMoreRow.qml`, `CcSliderRow.qml`) | yes: arrows in 2D, Tab to discs, Enter or Space, Left/Right 5% | yes |
| header: Edit (`CcIconButton`) | Space | yes |
| header: pin, settings, power (`sidebarRight/SidebarRightContent.qml:197-225`, `GroupButton`) | Space; pressing pin drops the keyboard | Tab-reason border only; names on hover only |
| Wi-Fi and Bluetooth lists (`CcWifiPage.qml:34`, `CcBluetoothPage.qml:34`) | **gap**: the ListView takes Up/Down; Enter does nothing on a row; a row below the 230 px window stays clipped | none when clipped |
| Wi-Fi password (`WifiNetworkItem.qml:56-74`) | Tab reaches it; not focused when it appears | style highlight |
| Sound and Power lists (`CcSoundPage.qml`, `CcPowerPage.qml`) | yes | yes |
| Display, Battery, Edit pages (`CcDisplayPage.qml`, `CcBatteryPage.qml`, `CcEditPage.qml`) | yes, but Tab leaks into the hidden panel under the page; Night Light warmth unusable by keys (`CcDisplayPage.qml:29-40`) | none once it leaks |
| notification group (`modules/common/widgets/NotificationGroup.qml:70-80`) | Tab; Enter expands; Delete clears | yes |
| a notice's buttons (`NotificationItem.qml:252-372`) | only once expanded; **Enter on any of them folds the group, Delete on any of them clears the group** | yes; none when clipped sideways |
| links in a body (`NotificationItem.qml:208-231`) | **pointer only** | n/a |
| a notice's `--exec` on click (`NotificationItem.qml:86-91`, `NotificationGroup.qml:91-96`) | **pointer only** | n/a |
| Clear all (`sidebarRight/notifications/NotificationCenter.qml:53-76`) | Space; focus is lost after | yes |
| System group (`sidebarRight/notifications/SystemGroup.qml:29-37`) | Enter expands, Delete clears; its small buttons Space only, Enter taken by the group; system notices have no action or exec (`services/notification-system.js:20-34`) | yes; names on hover only |
| pinned panel (`SidebarRight.qml:102-104, 134-140`) | **no keys until a click**; Escape closes nothing | n/a |

### 1d. The assistant window, pane by pane

Source: the assistant pass, checked against `ChatTranscript.qml:228-233`, `MessageCodeBlock.qml:282-288`, `ThreadsPane.qml:80-86`, `Intelligence.qml:42` and `ChatComposer.qml:333-345`.

| Pane | Reachable | Focus mark |
| --- | --- | --- |
| rail, New chat, Close (`intelligence/IntelligenceRail.qml:29`, `IntelligenceContent.qml:158, 165`) | `Ctrl+1..5` and friends; the buttons are outside the Tab loop once the chat has a message | no |
| Chat | gaps: Tab loop, code-block trap, hidden paragraph stops, approval cards, model chip, attach menu, older messages | partly (tool rows, source rows, message controls) |
| Threads | yes: arrows, Enter, F2, Del, Ctrl+F, Ctrl+N | rows yes; row buttons no |
| Memory | gaps: an edited memory cannot be saved by key; no first focus; the list does not follow focus | no |
| Activity | rows yes; Cancel is a hidden stop while idle | rows yes |
| Context | yes; budget numbers on hover only | source rows yes |
| correction and feedback windows (`aiChat/feedback/*`) | a correction cannot be submitted by key; FeedbackWindow opens by IPC only | no |

### 1e. Settings, page by page

Source: the Settings pass, checked against `SettingsContent.qml:35-53, 72-80`, `ConfigSwitch.qml:34`, `ConfigSlider.qml:39-46` and the MaterialTextArea counts.
The window is a FloatingWindow (`modules/koompi/settings/SettingsWindow.qml:37`) or, standalone, an ApplicationWindow (`settings.qml:20`).
Pages step with `Ctrl+Tab` / `Ctrl+Shift+Tab` (wrap) and `Ctrl+PgDn` / `Ctrl+PgUp` (stop) (`modules/settings/SettingsContent.qml:37-52`).

| Page | Tab-reachable | Focus visible |
| --- | --- | --- |
| rail and titlebar | yes; the first-focused rail toggle does nothing on Space (`SettingsContent.qml:75-78`) | no |
| Quick, Bar, Background, Input, Bluetooth, Sound, Power, Privacy, Account | yes | partly (segmented groups) or no |
| General | gaps: locale field traps Tab; language popup highlight invisible | partly |
| Interface | gaps: 7 font fields trap Tab | partly |
| Displays | gaps: night-light warmth unusable by keys, gamma very slow; Keep/Revert not focused | partly |
| Shortcuts | search field only; list not scrollable by keys | field yes |
| Network | password field not focused when it appears | partly |
| AI | gaps: 6 single-line fields trap Tab; "Get a key" link pointer only; forms drop focus | partly |
| Services | gaps: 11 single-line fields trap Tab | partly |
| About | 2 links pointer only | no |

---

## 2. Gap list, most-used first

The first two are causes shared by every surface. Fixing them once in the shared widget closes most of the "focus visible: no" and "Space only" entries above.

1. **No focus mark on the RippleButton family, everywhere.** read in code.
   - `RippleButton.qml:134-151` colours only for hover and toggled.
   - `DialogButton.qml:27-34` and `DialogListItem.qml:28-34` draw a ring only when a `scheme` is passed. Settings, polkit and the assistant pass none.
   - Also unmarked: `NavigationRailButton.qml:47-58`, `StyledSwitch.qml`, `StyledSlider.qml:200-221`, `StyledSpinBox.qml`, `StyledComboBox.qml`, `StyledRadioButton.qml`, and `MaterialTextArea.qml:30-38` (an underline colour only).
   - `GroupButton.qml:121` keys its border on `focus` plus the focus reason, so it goes stale inside a FocusScope.
   - Hit on: the island (all `IslandIconButton`/`IslandPill`), every Settings page, the assistant's rail, header, composer, approval cards and memory, Search's Lens/SongRec, the wallpaper picker, cheatsheet, tour, welcome, polkit, region toolbar, screen translator, lock buttons.
   - Fix:
     - make `CcFocusRing`'s `scheme` optional, falling back to a theme colour such as `Appearance.colors.colOnLayer0`, and instantiate it once inside `RippleButton`; Search rows, which draw their own selection, opt out;
     - drop the `!!root.scheme` guard in DialogButton/DialogListItem;
     - add one ring line each to NavigationRailButton and the Styled* controls;
     - switch GroupButton to `activeFocus`.
2. **Enter does not press a button, and where Enter bubbles up it does something else.** seen in a nested run (a focused Button: Return 0 clicks, keypad Enter 0, Space 1); the parents' handlers read in code.
   - Enter goes to the parent. There:
     - `NotificationGroup.qml:72-79`: Enter on a notice's action folds the group; Delete on any child clears the whole group;
     - `SystemGroup.qml:29-37` does the same;
     - `WallpaperSelectorContent.qml:87-89` applies the grid's wallpaper and closes;
     - `aiChat/AiChat.qml:47-58` throws focus to the composer.
   - The tour's Next assumes the focused button takes Return (`Tour.qml:119-122`); it does not.
   - Fix:
     - add Return/Enter → `click()` to RippleButton. Precedent: `AskButton.qml:26-27`, `AiMessageControlButton.qml:31-36`, `overview/SearchItem.qml:152-155`;
     - the two group handlers act only when the group itself has `activeFocus`.
3. **Search: the selected row's action buttons cannot be pressed by key** (`overview/SearchItem.qml:332-365`). These are an app's desktop actions, a file's Show folder, a clipboard entry's Copy. Tab is completion (`SearchWidget.qml:267-277`). Only Shift+Delete runs Delete (`SearchItem.qml:146-151`). read in code.
   - Fix: Right on a row moves into its actions, Left comes back, Enter or Space presses. The row stays selected while one of its actions has focus. Add a ring, and "→ Actions" in the key hints (`SearchWidget.qml:31-48`).
4. **The bar never takes the keyboard, so the global menu and the tray button cannot be opened** (`Bar.qml:96-98`; `GlobalMenu.qml:395-398`; `SysTray.qml:168-176`; also the first-run hint, `WorkspaceHelp.qml:110`). read in code.
   - On Wayland, Qt 6.10+ apps hide their own menubar and export it to the bar (`docs/navigation.md`, "Qt 6.10 and later only export it on the app's own D-Bus connection, and hide the menubar in the window"). Those apps' menus therefore have no keyboard path at all.
   - Fix: one global chord, **`Super+B`** (bar). It is free: checked against every expanded bind in `keybinds*.lua` and `custom/keybinds.lua`, and no doc reserves it.
     - Pressing it gives the bar `OnDemand`.
     - Focus lands on the focused app's first menu title, or the first bar item when the app has none.
     - Left/Right walk the bar's items in order: identity, menu titles, chips, tray, mode lights, update glyph, input source, Wi-Fi, battery, clock.
     - Enter, Space or Down does what a click does. Inside an open menu the existing `GlobalMenu.handleKey` takes over, and inside the tray list `SysTrayList.handleKey` does.
     - Escape gives the keys back.
     - Each item wears `CcFocusRing` with the bar's scheme.
   - This is the entry only; the menus' look is job U's.
5. **Notification group: Enter or Delete on a notice's button acts on the group** (`NotificationGroup.qml:72-79`, `SystemGroup.qml:29-37`). Delete on an action clears every notice of that app. read in code. Fix as in 2.
6. **Assistant: Tab is a closed loop between the composer and the transcript** once the chat has a message. read in code; the TextArea behaviour seen in a nested run.
   - The composer hands Tab to the transcript (`ChatComposer.qml:190-197`), and the transcript hands Backtab back to the composer (`ChatTranscript.qml:228-233`).
   - The composer has no Backtab handler, and a TextArea types a tab for Shift+Tab. So Shift+Tab in the composer puts a tab into the message instead of moving.
   - The result: the rail, New chat, Close, attach, send and the status pill's Stop/Retry/Set key are on no keyboard path at all.
   - Fix: drop `Key_Backtab` at `ChatTranscript.qml:229` (Escape already returns to the composer). Give the composer's handler a Backtab branch that moves focus to `nextItemInFocusChain(false)`.
7. **Assistant: answers trap Tab.** read in code.
   - Read-only answer TextAreas are hidden Tab stops (`aiChat/MessageTextBlock.qml:140`, `MessageCodeBlock.qml:263`).
   - A code block's handler takes Tab with any modifier and inserts four spaces (`MessageCodeBlock.qml:282-288`), so Tab and `Ctrl+Tab` cannot leave it.
   - Collapsed thinking text is still focusable (`MessageThinkBlock.qml:141-143`).
   - Fix: `activeFocusOnTab: editing`; guard the handler with `editing && modifiers === NoModifier`; `visible: !collapsed`.
8. **Assistant and island: an approval cannot be given by key.** read in code.
   - Nothing focuses a pending card (`aiChat/approval/ApprovalCard.qml:269-315`).
   - In the island, Ask's "Open in window", which it marks strong when approval is needed, is NoFocus (`AskView.qml:269-276`, `AskButton.qml:20`).
   - Fix: Tab from the composer lands on the newest pending card's Reject (the safe default), with a ring. In the island, see 15.
9. **Settings: focus does not enter or follow the page.** read in code.
   - The first focus is the rail toggle, which acts by `downAction` only (`SettingsContent.qml:75-78`).
   - A page change destroys the focused control and Tab restarts at the top (`:197-258`).
   - `ContentPage.qml` and the rail Flickable (`:149-188`) never scroll to the focused control.
   - Fix: `onClicked` at `:76`; focus the page's first control in the Loader's `onLoaded`; one reveal-on-focus in ContentPage (the panel has one, `SidebarRightContent.qml:81-111`).
10. **Settings: 26 single-line values are MaterialTextAreas.** Tab and Shift+Tab both type a tab into them, and Enter a newline. They save on every change, so the tab lands in the config at once, and neither direction leaves the field. read in code; the TextArea behaviour seen in a nested run.
    - Where: `GeneralConfig.qml:59`; `interface/FontsSection.qml:58-148` (7); `AiConfig.qml:68, 74, 90, 96`; `ai/MemorySection.qml:90, 97`; `ServicesConfig.qml:42-272` (11). A tab in a Search prefix field breaks that prefix.
    - Fix: MaterialTextField; keep a TextArea only for the system prompt (`AiConfig.qml:332`).
11. **Tray contents are pointer only.** read in code.
    - Rows: Pin (`SysTrayListRow.qml:115-121`), Menu (`:131-137`), right-click (`:52-58`).
    - A tray app's menu (Quit, Show) has no key handling and no grab (`SysTrayMenu.qml:12`), and the list hands it no keys (`SysTrayList.qml:149-150`).
    - Pinned icons (`SysTrayItem.qml:53-66`).
    - Fix:
      - in `SysTrayList.handleKey`, Right or the Menu key opens the highlighted row's menu and `P` pins;
      - forward keys to `SysTrayMenu` as GlobalMenu forwards them down its popup chain (Up/Down/Enter/Left/Escape);
      - pinned icons are reached by the `Super+B` walk (4).
12. **Right panel: the Wi-Fi and Bluetooth lists take Up/Down themselves** (ListView key navigation, `CcWifiPage.qml:34`, `CcBluetoothPage.qml:34`). A focused row below the list's 230 px stays clipped (`SidebarRightContent.qml:81-98` scrolls only the outer views). read in code.
    - Fix: `keyNavigationEnabled: false`; let reveal walk every Flickable ancestor, horizontally too.
13. **Assistant: Escape does not close after a visit to Threads or Memory.** read in code.
    - Both search fields eat Escape even when empty (`intelligence/ThreadsPane.qml:83-86`, `aiChat/memory/MemoryBrowser.qml:251-253`), and the window reopens on the last pane (`IntelligenceContext.qml:24`).
    - From the slash popup or the attach menu, Escape closes the whole window and loses the draft (`ChatComposer.qml:264-279`, `AiChat.qml:47-58`).
    - Fix: take Escape only when there is text to clear; Escape first closes a popup or menu.
14. **Overview: a window cannot be moved to a desk or closed from the keyboard.** Moving is drag only (`overview/OverviewWindow.qml:129-142`) and closing middle-click only (`:143-145`). Arrows walk desks only, and Tab repeats them (`OverviewWidget.qml:96-103, 145-146`). read in code.
    - Fix: Tab/Shift+Tab walk the selected desk's windows; the match ring already exists (`OverviewWindow.qml:61-62`).
    - The existing chords then act on that tile: `Super+Q` closes it, `Super+Alt+1..0` sends it.
    - In the nested run, `Super+Q` pressed while an `Exclusive` layer held the keys closed nothing, and the layer received the key. So the overview's own Keys handler can take these two chords and act on the selected tile, with no submap, provided the check below holds.
    - Check one thing first: the overview is `OnDemand` (`OverviewPanel.qml:38`), and the run did not press the chord under an `OnDemand` layer or with no layer up. If Hyprland does fire the bind there, use a submap entered while the overview is open, with the VM submap as precedent (kb:363).
15. **Island Ask and Translate: their buttons are NoFocus.** read in code.
    - Ask: Copy answer, New chat, Open in window, Open Settings (`AskView.qml:258, 264, 269, 143`).
    - Translate: source and target language, swap, copy result (`TranslateView.qml:130, 155, 149, 272`).
    - Plain Tab is taken by the Ask/Translate turn (`AskPage.qml:38-46`), so these need another way in.
    - Fix: drop `focusPolicy: Qt.NoFocus` at `AskButton.qml:20`; it already presses on Return. Down from the Ask field, or from the Translate field's last line, enters the button row; Left/Right walk it; Up or Escape returns.
16. **Lock screen: the keyboard layout cannot be switched while locked.** `Super+Space` has no `locked = true` (kb:86-87). The lock shows the layout code (`lock/LockSurface.qml:365-369`) and offers Fcitx only as a pointer tray item (`:373-380`). Nothing resets the layout on lock. read in code.
    - Someone locked in Khmer types an English password into the wrong layout and cannot fix it from the keyboard.
    - Fix: `locked = true` on the `Super+Space` bind.
17. **Right panel: focus is lost or stale.** read in code.
    - Clearing a group, a notice or Clear all drops focus to the Loader, where the arrows stop working.
    - Initial focus returns to whatever last opened a page (`SidebarRightContent.qml:34-53, 120-122`).
    - Under an open page, Tab walks the hidden panel (`:157-165`).
    - Fix: move focus to the next group, Clear all or the last row on a clear; clear `returnTo` after use; `enabled: drawer.length === 0` on the panel under a page.
18. **Notifications: body links and `--exec` are pointer only, and system notices have no action** (`NotificationItem.qml:208-231, 86-91`; `NotificationGroup.qml:91-96`; `services/notification-system.js:20-34`). A KOOMPI crash notice's report can be opened only while it is on screen (`Super+Alt+,`). read in code.
    - Fix: an "Open link" NotificationActionButton when a body holds a link, as Copy path works for files; Enter on a collapsed single-notice group runs the exec as the click does; carry the newest notice's exec into the System group's rows.
19. **Names and help on hover only** (`modules/common/widgets/StyledToolTip.qml:12`, `ContentSubsection.qml:21-37`). read in code.
    - The panel's pin, settings and power have no `Accessible.name`.
    - Some chords are named only in a tooltip: `QuickConfig.qml:141, 155`, `BackgroundConfig.qml:68`.
    - So are the assistant's model, endpoint and token counts.
    - Fix: StyledToolTip also shows on `parent.visualFocus`; the assistant rail's tips name their `Ctrl+number`, as the island's marks now do.
20. **Lists that do not follow focus**: the assistant's transcript, Memory, Context and Activity (no `positionViewAtIndex`), Settings pages and rail, the cheatsheet, the welcome guide. In the transcript, Up/Down move an invisible `currentIndex`, so an older answer cannot be copied or regenerated by key. read in code.
    - Fix: the same shared reveal-on-focus as 9, and the Threads pattern (`ThreadsPane.qml:114, 123`) for the transcript.
21. **Night Light warmth cannot be set by keys, in Settings and in the panel.** read in code.
    - `ConfigSlider.qml:39-46` exposes no `stepSize`, so it steps 0.1 K on 1000–6500 K (`DisplaysConfig.qml:337-347`), and gamma needs about 5 presses per 1%.
    - `CcDisplayPage.qml:29-40` / `CcScale.qml`: same, and `from > to` makes Right move left.
    - Fix: alias `stepSize` in ConfigSlider (100 K, 1%); CcScale steps 5% along the visual direction, as `CcSliderRow.step` does.
22. **Right panel pinned: no keys until a click; pressing pin by Space drops them; Escape closes nothing** (`SidebarRight.qml:30-33, 102-104, 134-140`). read in code.
    - `tests/test_pinned_panel_focus.sh` asserts this on purpose, so it is a founder decision.
    - Fix with no new chord: `Super+N` on a pinned panel hands it the keys, and Escape gives them back.
23. **Settings: every ConfigSwitch is two invisible Tab stops** (`ConfigSwitch.qml:34`, inner StyledSwitch). That is about 75 extra presses. read in code. Fix: `focusPolicy: Qt.NoFocus` on the inner switch.
24. **Revealed fields and confirmations are not focused.** read in code.
    - Settings: Wi-Fi password (`NetworkConfig.qml:94-111`), the endpoint form (`ai/EndpointForm.qml:53-125`), remove confirmations (`ai/ApiKeyRow.qml:67-85`, `ai/CustomEndpoints.qml:73-92`), Displays Keep/Revert (`DisplaysConfig.qml:272-291`).
    - The panel's Wi-Fi password (`WifiNetworkItem.qml:56-74`).
    - Fix: `forceActiveFocus()` on reveal, as `ApiKeyRow.qml:64` already does; Escape means Cancel/Revert.
25. **Settings has no Escape** (only page shortcuts, `SettingsContent.qml:37-52`); the welcome guide has none either. read in code. Fix: `Shortcut { sequence: "Escape"; onActivated: root.closeRequested() }`.
26. **Assistant: edits cannot be saved by key** (`aiChat/memory/MemoryEntry.qml:142-182`, `feedback/CorrectionDialog.qml:132-147, 249-277`). Tab types a tab, and Save comes after the editor. read in code. Fix: the existing `Ctrl+S` (`AiMessage.qml:193-196`) in both.
27. **Assistant composer extras.** read in code.
    - The model chip is a MouseArea (`composer/ChatStatusBar.qml:214-219`; `/model` works).
    - "Add a provider" is NoFocus (`ModelPicker.qml:57, 290-299`).
    - The attach menu has no key (`ChatComposer.qml:289`; `/attach PATH` covers files only).
    - Send and scroll-to-bottom ignore Space (`ChatComposer.qml:333-345`, `ScrollToBottomButton.qml:29`; Enter and Ctrl+End cover them).
    - The agent's Cancel is a hidden Tab stop while idle (`AgentActivityPanel.qml:25-26`).
28. **Lock screen: Suspend, Shut down and Restart cannot be reached.** Focus is forced back to the field every second (`LockSurface.qml:83-89`) and on every unhandled key (`:125-137`). `Super+Shift+L` sleeps (locked), but the shut-down chord is not `locked` (kb:402-403). read in code.
    - Fix: poll only when nothing in the lock has focus, so Tab reaches the three buttons. They keep their own password guard.
29. **Tour: the Launchpad step takes the keyboard**, so Right, Left and Escape cannot reach the tour while it is up (`Launchpad.qml:36-37` Exclusive, `Tour.qml:90-91` OnDemand). read in code. Fix: the Launchpad asks for `OnDemand` while `tourOpen`.
30. **Wallpaper picker.** read in code.
    - The first focus is not the filter (`WallpaperSelectorContent.qml:124, 438-445`), and the first Tab is appended to the filter as text (`:102-108`).
    - AddressBar's parent-folder and edit buttons use `downAction` only (`common/widgets/AddressBar.qml:38, 111`).
    - Fix: let Tab and Backtab through and append only printable text; `onClicked`.
31. **Cheatsheet.** read in code.
    - Only the first match runs by key (`CheatsheetKeybindsCategory.qml:159-166`).
    - No key scroll (`CheatsheetKeybinds.qml:120-128`).
    - About 118 Element tiles are actionless RippleButtons in the Tab order (`ElementTile.qml:6`).
    - Fix: Up/Down in the field move the "Enter runs" row and reveal it; `focusPolicy: Qt.NoFocus` on the tiles.
32. **Search details.** read in code.
    - Up past the first row lands on a RowLayout (`SearchWidget.qml:219`; fix `KeyNavigation.up: searchBar.searchInput`).
    - Down with one row selects nothing (`:222-225`; fix `Math.min(1, count - 1)`).
    - Hover also reads as selected (`SearchItem.qml:59`).
    - Lens and SongRec are reachable only by Shift+Tab, unmarked (`SearchBar.qml:122-177`); both also have chords or commands.
33. **Snap halves and quarters are pointer only** (the snap preview rides `Super+drag`). `Super+Shift+arrows` moves a window (kb:217-222), and for a floating window that is not a snap. read in code.
    - Fix with no new chord: on a floating window, `Super+Shift+arrow` takes the rectangle the snap preview gives that edge.
34. **Region tools: Escape is the only key.** The Full screen button is reachable by Tab and Space, unmarked. Window targets are pointer only. read in code.
    - Fix: Enter in the selector takes the whole screen, as the toolbar's Full screen does (`RegionSelection.qml:262-268`).
35. **Launchpad has no keyboard door.** This is a recorded decision (`docs/navigation.md:36, 95`) that now meets the founder's rule. Search already launches every app by key. read in code.
    - Smallest fix with no new chord: a Search command "Launchpad" in `services/commandTree/Entries.qml`. If the founder wants a chord, bind the existing `launchpadToggle`; `Super+Shift+Tab` is free and sits beside the overview's `Super+Tab`.
36. **aiControl Pause/Resume is pointer only** (`AiControl.qml:134-143`). read in code. Fix: Search commands, no chord.
37. **Timer chip with `island.enable` off**: pomodoro start/pause has no key (`Pomodoro.qml:44-49`, `Island.qml:86-87`). read in code. Fix: `islandTimer` falls back to `TimerService.togglePomodoro()` when the island is off, as the chip does.
38. **First-run workspace hint has no key to dismiss** (`WorkspaceHelp.qml:110`). read in code. The `Super+B` walk (4) reaches it.
39. **Island: a lyric line seeks by click only** (`LyricsLines.qml:88-92`). read in code. Low: the seek bar covers it.
40. **Settings, smaller items.** read in code.
    - The language combo's popup highlight is invisible (`StyledComboBox.qml:95-105`).
    - "Get a key" (`ai/ApiKeyRow.qml:122-133`) and two About links (`About.qml:33-40, 109-117`) are pointer only.
    - The Shortcuts list and About cannot be scrolled by key.
    - At a width of 900 px or less the rail is icons only, with names on hover only.
41. **Assistant help.** `composer/KeyboardHelpSheet.qml:17-34` says "a binding that is not here does not exist" but leaves out `Ctrl+1..5`, `Ctrl+Tab`, `Ctrl+PgUp/PgDn`, `Ctrl+B`, `Ctrl+N`, `Ctrl+S`, F2, Del and Ctrl+F. read in code.

**Count: 41 gaps.** Not counted as gaps:
- the OSK's pin (it is a pointer keyboard by design);
- per-monitor desk moves (no pointer path either);
- `regionRecordWithSound`, which has no path at all, pointer or key (section 3).

---

## 3. GlobalShortcuts declared in QML with no Lua bind and no Search command

Method: every `GlobalShortcut { name: … }` (60 declarations, 56 names) grepped as `quickshell:<name>"` against `keybinds*.lua`, `custom/keybinds.lua` and `general.lua` (gestures). read in code.

| Name | Declared | What covers it |
| --- | --- | --- |
| `islandMedia` | `island/Island.qml:303-307` | nothing direct; `Super+M` opens Now Playing only while something plays |
| `launchpadToggle` | `launchpad/Launchpad.qml:83-90` | nothing: `launchpadOpen` and `launchpadClose` are the pinch gestures (`general.lua:41-55`); no key, no Search command |
| `regionRecordWithSound` | `regionSelector/RegionSelector.qml:113-117` | nothing at all: `Super+Shift+Alt+R` and Search record the whole screen with sound, not a region; IPC `region recordWithSound` only |
| `controlCenterToggle` | `sidebarRight/SidebarRight.qml:248` | alias of `sidebarRightToggle` (`Super+N`) |
| `barOpen`, `barClose` | `bar/Bar.qml:287, 296`; `verticalBar/VerticalBar.qml:237, 246` | aliases; `barToggle` is `Super+J` |
| `cheatsheetOpen`, `cheatsheetClose` | `cheatsheet/Cheatsheet.qml:235, 244` | aliases; toggle `Super+/` |
| `intelligenceOpen`, `intelligenceClose` | `intelligence/Intelligence.qml:142, 151` | aliases; toggle `Super+A` |
| `oskOpen`, `oskClose` | `onScreenKeyboard/OnScreenKeyboard.qml:159, 168` | aliases; toggle `Super+K` |
| `sessionOpen`, `sessionClose` | `sessionScreen/SessionScreen.qml:359, 368` | aliases; toggle `Ctrl+Alt+Delete` |
| `sidebarRightOpen`, `sidebarRightClose` | `SidebarRight.qml:263, 271` | aliases; toggle `Super+N` |
| `overviewWorkspacesOpen`, `overviewWorkspacesClose` | `overview/OverviewPanel.qml:100, 107` | the 4-finger gestures; toggle `Super+Tab` |
| `searchToggle` | `overview/SearchPanel.qml:135` | alias; Search opens on `Super` release (`searchToggleRelease`) |
| `brightnessIncrease`, `brightnessDecrease` | `services/Brightness.qml:251, 257` | the brightness keys call IPC `brightness increment/decrement` instead (kb:75-78) |
| `osdVolumeTrigger`, `osdVolumeHide` | `island/peek/PeekHost.qml:170, 176` | internal; the volume peek is raised by the volume change itself |
| `lock`, `lockFocus` | `common/panels/lock/LockScreen.qml:162, 171` | called by `hypridle.conf` and `koompi-session`; `Super+L` runs `loginctl lock-session` |

Real gaps from this list: `islandMedia` (low), `launchpadToggle` (gap 35), `regionRecordWithSound` (a capability with no door; bind it or delete it).

## 4. Bar click actions with no keyboard equivalent

All read in code. Each is closed by gap 4 (`Super+B`) plus 11 for the tray.
1. A global menu title: open the app's menu (`GlobalMenu.qml:395-398`).
2. The tray button: open the list (`SysTray.qml:168-176`).
3. A tray row's Pin (`SysTrayListRow.qml:115-121`), Menu (`:131-137`) and right-click menu (`:52-58`).
4. Any entry of a tray app's menu (`SysTrayMenu.qml`, `SysTrayMenuEntry.qml`).
5. A pinned tray icon: activate and menu (`SysTrayItem.qml:53-66`).
6. The first-run workspace hint's dismiss (`WorkspaceHelp.qml:110`).
7. The timer chip with `island.enable` off: start and pause the pomodoro (`Pomodoro.qml:44-49`).

Covered through Search rather than a chord: the update glyph's popup actions and middle-click (Search "Install updates", "Check for updates"), and the Keep awake and Do Not Disturb lights.
The window identity's menu takes no key by decision, and every entry in it has its chord.

## 5. Where `docs/navigation.md` is wrong or short

All read in code; line numbers are `docs/navigation.md` on `e8263472e`.

**Keyboard map (from :208).** It leaves out chords that ship:
- `Super+Shift+Escape` (stop the assistant, `keybinds_ai.lua:8`);
- `Ctrl+Super+V` (volume mixer);
- `Ctrl+Alt+R` (record screen, no sound);
- `Super+Shift+W` (Brave);
- `Super+Shift+E` (capture signature);
- `Ctrl+Super+Shift+Alt+W` (office);
- `Super+Alt+Shift+W` and `Ctrl+Super+Alt+W` (wallpaper sources, `keybinds_shell_extra.lua:25-28`);
- `Shift+Super+/` (the tour; it appears only in prose at :548);
- `Shift+Super+Alt+/` (welcome guide);
- `Ctrl+Super+Alt+/` (edit user keybinds);
- `Ctrl+Super+Up/Down` (jump 5 desks);
- `Ctrl+Super+\` (resize to 640x480).

It also does not say that re-running a record chord stops a recording (`record.sh:49-51`).

**Island (:101 and the island section).**
- "Left and Right outside a text field step through them": not on the month grid or the seek bar, which take the arrows.
- `Ctrl+1..4` count the marks on show, so `Ctrl+1` is Day when nothing plays.

**Quick settings (from :400).**
- "the arrows move inside the list, Enter picks": true for Sound and Power. For Wi-Fi and Bluetooth the ListView takes the arrows, and Enter does nothing on a network or a device.
- "Tab walks the panel in order": with a page open, Tab walks the hidden panel under it.
- "the focused control wears a ring in the panel's text colour": not on clipped list rows, after a clear or under a page; the header's three buttons use GroupButton's border.
- "a second Escape closes": not when pinned.
- "Escape or Back returns": Back takes Space, not Enter.
- "`tests/test_control_center.sh` drives all of this with real keys": it drives no keys inside a list, the password prompt, the Display or Battery pages, the sliders (it uses `probe sliderStep`) or the notifications.

**Notifications (:46).** "Tab reaches a group, Enter expands it, Delete clears it" is true on the group, but Enter and Delete on any button inside it hit the group too.

**Search.**
- :33 "on the selected app row the desktop entry's actions are labelled buttons": file and clipboard rows get them too, at most four show, "selected" includes hover, and no key presses them.
- Shift+Delete on a clipboard row is not written down.
- :242 says clipboard and emoji set their own flags; they are prefixes on `searchOpen` (`SearchPanel.qml:49-65`). The behaviour it describes is right.

**Overview.**
- :570 files Mission Control under "not yet built"; it is built.
- :582 "4-finger up or down toggles it": up opens, down closes, as :17 and :93 say. `docs/manual/03-desks.md:42` has the same slip.

**Launchpad.**
- :489 "closes on Escape": the first Escape clears a typed query.
- :36 and :95 "gesture-only": the tour opens it (`tour/steps.js:52`) and `launchpadToggle` is registered unbound.

**Assistant (:40-42).** It names only `Ctrl+B` of the window's keys. It also says Escape closes the window, which is not so after a visit to Threads or Memory (gap 13).

**Panel contract (:460-490).** "Bar popups … no key opens one" is right, and it is why the updates popup, the tray list and the first-run hint have no keyboard path.

## 6. Free chords, checked

Checked with a script that expands every loop in `keybinds.lua` and `keybinds_groups.lua` and reads every `hl.bind` in the five shipped files and `custom/keybinds.lua` (174 distinct chords bound).
- Free: `Super+B`, `Super+G`, `Super+R`, `Super+U`, `Super+Y`, `Super+Z`, `Super+F2`, `Super+F10`, `Super+Shift+Tab`, `Super+Alt+Tab`, `Super+Alt+N`, `Super+Alt+L`, `Super+Alt+P`, `Super+Delete`, `Super+Home`.
- Bound: `Super+Escape` (Kiri cancel), `Super+O`, `Super+Alt+,`, `Super+Shift+/`.
- `Super+G` is the old widget-overlay idea in `docs/design/island-2026-11.md:299` and the brainstorm.

Only two gaps need a global chord:
- the bar (gap 4): **`Super+B`**;
- the Launchpad, only if the founder wants a chord rather than a Search command (gap 35): **`Super+Shift+Tab`**.

Everything else is a key inside a surface that already has the keyboard, or an existing chord given its natural target (`Super+Shift+arrows`, `Super+Q`, `Super+Alt+N`, `Super+N`, `Super+Space` with `locked`).

## 7. Nested run

**Method.**
- One probe was queued through `.work/tools/heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 …` and run in a nested Hyprland inside a headless `kwin_wayland --virtual`, with a private bus (`tests/private-bus.conf`). It never touched the live session.
- The setup:
  - `follow_mouse = 1`, as shipped;
  - the bind `SUPER + Q` → close window;
  - `QT_QPA_PLATFORMTHEME=qt6ct` and `QT_QUICK_CONTROLS_STYLE=Basic`, as the shell runs.
- A small Quickshell config made the surfaces:
  - two toplevels, A and B;
  - an `OnDemand` overlay layer;
  - an `Exclusive` overlay layer;
  - an `OnDemand` layer under a `HyprlandFocusGrab`;
  - a `FloatingWindow` C;
  - a window with a Button, a TextArea and a second Button.
- Each surface had a text field. Keys were typed with `wtype`, and the probe read back which field got them. The pointer was parked over A with `tests/wl_virtual_pointer.py`, and the keyboard was given to B.
- The script is in the scratchpad at `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/focusprobe/run.sh`, with `inner.sh` and `probe.qml` beside it. The log is `run2.log` in the same folder.

**Readings** (`run2.log`):

| Step | What happened |
|---|---|
| Pointer over A, keyboard to B | B got "w" |
| `OnDemand` layer mapped | it got "1"; the active window was still B |
| `OnDemand` layer unmapped | B got "2", although the pointer was over A |
| `Exclusive` layer mapped, then unmapped | it got "1"; then B got "2" |
| Grab layer mapped, then unmapped | it got "1"; then B got "2" |
| Toplevel C opened, then closed | C was active and got "1"; then B was active and got "2" |
| Focused Button: Return / keypad Enter / Space | 0 / 0 / 1 clicks |
| TextArea: Tab | text became `"\t"`, focus stayed in the TextArea |
| TextArea: Shift+Tab | text became `"\t"`, focus stayed in the TextArea |
| `Super+Q` while the `Exclusive` layer was up | no client closed; the layer got "q" |

**What it settles.**
- Focus goes back to the window that had it, not to the window under the pointer, for every surface kind the shell uses. So "closes and returns focus" in section 1 is yes wherever the surface closes by key.
- Buttons press on Space only (gap 2).
- A TextArea traps Tab and Shift+Tab (gaps 6, 7, 10).

**What it does not settle.**
- The run used generic surfaces of the same kinds, not the shell's own. It did not start the KOOMPI shell.
- It did not test a layer that switches from `None` to `OnDemand` without remapping (the bar's menu path, the pinned right panel).
- `Super+Q` was not pressed with no layer up, so the run does not show whether `wtype`'s keyboard fires compositor binds at all. "The bind did not fire under an `Exclusive` layer" is solid only if it does. Gap 14 says to check that before choosing between the overview's own key handler and a submap.
- Quickshell logged that it was built against Qt 6.12.0 while the system has Qt 6.12.1. It ran without trouble, but the same mismatch is on this machine's live shell.
