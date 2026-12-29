# Navigation model

This document fixes which shell surface owns what, so a new feature has one obvious home and a shortcut has one meaning.
It describes the desktop as shipped.
Where this document and the code disagree, the code is the defect.

Source of truth for the bindings themselves is `dots/.config/hypr/hyprland/keybinds.lua`, for gestures `dots/.config/hypr/hyprland/general.lua`, and for surface state `dots/.config/quickshell/koompi/GlobalStates.qml`.
The `Super+/` cheatsheet is generated from the `description` field of each bind, so a bind without a description is invisible to users.

## Roles

Four roles, and nothing else may claim a primary gesture or a bare `Super` chord.

| Role | Question it answers | Surface | Opened by | State |
| --- | --- | --- | --- | --- |
| Overview | "where are my windows" | `OverviewPanel.qml` | `Super+Tab`, 4-finger up (down closes) | `overviewOpen` |
| Today | "what is waiting for me, what can I switch" | the right panel, `SidebarRight.qml`: quick settings, then notifications | `Super+N` | `sidebarRightOpen` |
| Apps and search | "show me my apps, take me to a thing" | `Launchpad.qml`, a column at the screen's top left under the bar's logo; the dock, `Dock.qml`, one row at the bottom edge | `Super` release, the KOOMPI logo at the bar's left end, 4-finger spread; the dock: its tab, `Super+B` | `launchpadOpen`, `dockOpen` |
| Island | "what is live right now, and what is my day" | `Island.qml`, under the bar's centre | `Super+M` | `islandOpen` |

The apps column is the one launcher and the one search: nothing typed, it is the grid of apps; typed, the grid gives its place to one ranked list (`services/LauncherSearch.qml`, drawn by `launchpad/LaunchpadResults.qml`).
A query with no prefix asks every provider and draws the answers under headings, in this order when they have rows: Top Hit (the single best match across providers), Applications, Windows, Commands and Settings, Files, Calculator. Clipboard history and files in hidden folders answer only under their prefixes (`;` and the file prefix), so a copied password never shows while typing and config files do not crowd out documents.
Each section keeps five rows and a "Show all N" row that retypes the query inside that section's sigil, so the sigils stay as filters.
Web search is always the last row.
The ranking is `services/launcherSearch/ranking.js`: a name that is the query beats one that starts with it, then a word that starts with it, then one that contains it, and a tie goes to the earlier section.
A row that arrives late (files, after fd's 250 ms debounce, or a translation) joins its section, and neither the Top Hit nor the row under the keyboard cursor moves.
A file row shows its home-relative folder and its modified date, read for the whole result set by one `stat`, never a process per row.
Once `Up` or `Down` has moved onto a file row, `Space` toggles `koompi-quicklook` on it, and `Escape` puts the preview away before it clears the query; while typing, `Space` is a space. `Space` in Files does the same to its selection.
The desktop's own switches are reached the same way: three letters find a command like night light, create system snapshot or screen snip, and a command with a Hyprland bind draws that chord as keycaps, taken from `HyprlandKeybinds` by the bind's description (`bind` in `services/commandTree/Entries.qml` and `Captures.qml`).
The action scope (`/`) with nothing typed after it lists every command under its group heading.
`translate <text>` runs `trans -brief` with the engine and languages from `language.translator`, the call the island's Translate makes; the text goes to an online translator and the row says so, and Enter copies the result.
On the current app row the desktop entry's actions are labelled buttons in place of its second line; other rows show none until the pointer is on them.
Groups are headings, not levels, so there is no drilling and no back key, and a command the machine cannot run is absent rather than greyed — a laptop with no fingerprint reader never sees the enrolment row.
An empty query is the grid, the apps used most first, so the engine's Recent rows are not drawn.

The assistant is a utility surface, not a role, and it comes in two sizes on one thread: the island's Ask, one line under the bar (`Super+O`), and the Intelligence window, a card centred in the space the bar leaves, over a dimmed desktop (`modules/koompi/intelligence/`, state `intelligenceOpen`).
The window's Chat pane is the full chat from `modules/koompi/aiChat/` in one column of 720 px at most: the transcript with its approval cards, the composer with its slash commands and attachments, and the status line with the model picker; Threads, Memory, Activity and Context are its other panes, on a rail of icons at the card's left (`Ctrl+B` spells them out).
Ask's Open in window hands the thread to it, on the Chat pane at the newest message.
`Super+A` opens and closes the window, and `Escape` or a click on the dim outside the card closes it; its IPC target is `intelligence`: `toggle`, `open`, `close`, `pane <name>`.
On the Chat pane `Tab` and `Shift+Tab` walk one loop: the composer, send (Stop while an answer comes) and the status pill's fixes, attach, the model's name (`Enter` or `Space` opens the picker), the starters of an empty chat or the conversation, the rail's icons, New chat, Close, and round to the composer.
In the picker `Up` and `Down` move the highlight over the models and `Enter` takes it; `Down` past the last model reaches Add a provider, which takes the keys and the ring from the list's highlight and opens Settings on AI on `Enter` or `Space`, as a click does; `Up` goes back to the last model.
Qt hands `Tab` to the focused control, which walks the item tree (the rail first, the composer last) before any parent sees the key, so the pane takes the two keys as window shortcuts and orders the walk itself (`aiChat/focus.js`, `IntelligenceContent.stepFocus`); text being typed keeps `Tab` and hands it on, and the other panes keep Qt's order.
The conversation is one stop: the current message wears the ring round its words, `Up` and `Down` move between messages and keep the one with the keys in view, and `Tab` goes on into that message's own controls (a code block's Copy and Save, an approval's Reject and Allow, Copy, Edit and Delete).
A code block or an answer's words pass `Tab` on; a code block being edited indents with it.
`Escape` in the conversation goes back to the composer and closes the window anywhere else; a message deleted by key hands the keys to the one in its place, and a card answered by key leaves them on its message.
Scrolled up, the arrow to the newest message is the stop after the conversation; pressed by key, it goes to the end and leaves the keys on the newest message.
`tests/test_keyboard_assistant.sh` drives this with real keys.

**Today** is the right panel, quick settings over the notifications: a header of one row, the Quick settings title, then Edit, pin, settings and power; under it the quick settings, then the notifications in a list of their own that scrolls inside the panel.
The bar's clock shows the date directly above, so the header does not repeat it.
The notifications are grouped by app, each group with its own clear button (`Tab` reaches a group, `Enter` expands it, `Delete` clears it; on one of a notice's buttons `Enter` and `Space` press that button and `Delete` clears that notice, not the group), then Clear all.
A System group follows, collapsed: the senders in `notifications.systemApps` (KOOMPI and the kernel's memory notices by default) land there, identical summaries fold into one row with a count such as "Memory shortage avoided ×6", and a system notice never peeks louder than normal urgency, so it never stays on screen the way a critical one does.
It holds no cards: the events, the weather, the to-do list and the timer are the island's Day and Timer pages (`Super+Alt+C`, `D` and `T`), and `sidebarRight drawer calendar`, `todo` or `timer` opens nothing and answers with the island call that does.
The quick settings head the same panel; see "The quick settings" below.

It hangs from the bar at the screen's right edge, the apps card's mirror (job R1, 2026-12-06; before that it floated a gap below the bar and a gap in from the edge, a card with an edge of its own).
Attached, it is the bar's own surface grown down: its fill is the bar's `barSurface` every frame, flush against the bar's lower edge and the screen's right edge, a fillet where its left side leaves the bar and where its foot meets the screen's edge, a round far corner, square over the bar's hug corner, and no edge or outline of its own, so there is no line at either join.
`modules/koompi/bar/BarHungShape.qml` draws it: the apps card's shape for either side of the screen, mirrored here.
It is 436 px wide, the apps card's width, so the two columns are a pair (its controls had 405 px inside the old floating card), and as tall as what it holds: the header, the quick settings and every notification, up to the screen's height less the bar and the foot's fillet (12 px); past that the notifications' room scrolls inside it, as before.
When what it holds changes (More, a notification arriving or cleared, a drawer page taller than the panel) the card's lower edge eases there on `elementMove` and nothing else moves: the content is laid out where the card is going and the edge passes over it. A list unfolding under its row eases itself and the card keeps to it.
It slides out of the screen's right edge on `elementMoveEnter` and back on `elementMoveExit`, its top on the bar's edge every frame and its controls fading in behind the moving edge; with Reduce Motion it fades in 100 ms where it stands, and its height changes at once.
With a floating, hidden, bare or vertical bar, on a screen without a bar, or over a fullscreen window, it is a floating card one gap in from the corner, cut from the bar's glass over its own band (`BarCutFill`) with a 1 px edge in the separator colour.
It opens on the focused screen, which `SidebarRight` takes before the window shows and holds while the panel is out; the window's screen and visibility never come from the window's own `screen` (the quickshell 0.3.2 crash the island's tab hit).
Unpinned it is on the overlay layer, as the apps card is, so it shows over a fullscreen window; pinned it is on the top layer, with the bar.
Pinned, it keeps its own 436 px clear from its inner edge to the screen's right edge and no more (the old zone was 410 px: the card's 405 and the 5 px strip of wallpaper at its right that is gone); tiled windows end one `gaps_out` short of the card, the bar still spans the screen above it, and under a card shorter than the screen the column stays empty.
One surface hangs from the bar at a time: the island and the apps card each close an unpinned panel, and it closes each of them (`SidebarRight.qml` for the island, `GlobalStates.qml` for the apps card); a pinned panel is docked, not hanging, and stays.
`SidebarRightWindow.hang` is the one place that says the panel is out and flush on a screen: the bar it hangs from (null while it floats), `out` from the frame the slide starts, and the band of the screen it covers. It is a `BarHang`: while the panel is out, pinned too, the bar's tint keeps the floor its text asks over that band.
IPC target `sidebarRight` also has the readable `opened`, `pinned`, `screen`, `attached`, `reveal`, `card` and `heights` (asked for/given) that `tests/test_right_panel_flush.sh` reads.

**Island** hangs under the bar's centre (`modules/koompi/island/`), on the focused screen.
At rest nothing of it shows: it is called up with `Super+M` (or a page's own chord) and the chips, and goes when it is done. The founder, 2026-12-08: "we don't need the island bump there all the time. users know when and how they pull the island when they do super+m."
Attached, it comes out whole from under the bar's lower edge as the bar's own surface on its two fillets, and goes back under it; a peek does the same. Its window (layer `quickshell:island`) stays mapped at rest, empty and taking no input, so an open or a peek maps no layer: a layer mapped or unmapped while the right panel holds the shell's grab ended the grab and closed the panel.
`island.tab` (Settings, Interface, Island; off by default, on until 2026-12-08) brings back a tab at rest; the rest of this paragraph is that tab.
At rest, attached, with `island.tab` on, it is its tab: the bar's own surface let down from its lower edge at the centre, in the open island's shape at a smaller scale: a concave fillet each side where it meets the bar (6 px) and a corner as round as the height leaves below it (11 px), so each side is one curve and the foot is round; 45x17 px, 57 wide at the bar. In it is one glyph in the bar's text colour, a down chevron (`keyboard_arrow_down`; up under a bottom bar), which says the island comes down; the KOOMPI logo is the apps button at the bar's left and is not repeated here (`island/IslandTab.qml`, sizes in `IslandMetrics.qml`); nothing of the island is drawn inside the bar.
The tab is the island's resting shape in the island's own window (layer `quickshell:island`), which spans the screen from the bar's lower edge and keeps to no zone, so tiled windows are not pushed down by it; the window never shrinks while it stays on a screen (Hyprland draws a shrunk layer's old frame squashed once, which would tear the tab), so after an open it stays as tall as the island was, clear and taking input on the tab alone; opening grows the one shape from the tab to the page and closing shrinks it back, its fillets and corners easing from the tab's to the island's on the reveal's progress, and with Reduce Motion the shape changes at once and only the page and the chevron fade.
A click on the tab toggles the island (open, the padding where the tab was takes that click); at rest the click and hover target is the tab's width and 24 px down from the bar's edge, past the 17 px drawn, so over a maximised window it takes the top 18 px of the window's title area at the centre, 45 px wide, 7 more than the drawn tab covers. A rest shows its chord as a tip under the tab.
To the right of the workspaces sit two chips: what is playing, then a running pomodoro.
A peek is a pill under the bar: one icon, one line and an optional bar, no keyboard and no pointer input, gone after `osd.timeout` or its own duration, and never over an open island; attached, it comes out from under the bar and goes back under it, or with the tab on grows out of the tab and folds back into it.
The peek is the on-screen display: volume and mute, brightness, night-light gamma, the volume protection warning, a keyboard layout switch and `koompi osd` lines draw in it (`island/peek/PeekHost.qml`).
Open, it shows one page and under it the page row: each page's own glyph, the current one on a plate, one per page that has something to show; a click on a glyph switches to that page, `Ctrl+1` to `Ctrl+5` reach the glyphs by place from the keyboard, text field or not, and a rest on a glyph names its page and that key.
A switch is one move: the card goes to the new page's size while the old page fades where it stands and the new one fades in, on one progress inside 200 ms; with Reduce Motion the size snaps (a growing side first, a shrinking side last) and the fades take 100 ms.
A tooltip in the island waits half a second and opens outside the card, under it (above it under a bottom bar), level with its control; a glyph that says what it does has no tooltip.
Resting the pointer on a chip for 250 ms opens its page without the keyboard (`island.hoverOpen`), and leaving the chip and the island for 300 ms closes it.
`Super+M`, IPC, a click on the media chip or a click inside a hover-open island holds it open with the keyboard, until `Escape`, `Super+M` again or a click outside.
`Super+M` opens it on Now Playing while something plays, else on the first other page.
Opening it times out the notification on screen, as opening the right panel does, and closes the right panel unless it is pinned (one surface hangs from the bar at a time); one that arrives while it is open waits and peeks when it closes.
Attached, it is the bar's own surface grown down, a fillet each side: its fill is the bar's `barSurface` every frame, never a tint of the band under it, so there is no line where the two meet.
With a floating, hidden or vertical bar, or over a fullscreen window, it is a card one gap below the edge that comes out from under it, and there is no tab.
Over a fullscreen window means a window Hyprland holds fullscreen (`Super+F`, or the app's own request) on what that screen shows: its workspace, or a special workspace shown over it, such as Telegram's (`Super+T`); a maximized window (`Super+D`) and client-only fullscreen (`Super+Alt+F`) keep the bar. The island, the apps column, the right panel, the screen corners, the wallpaper and the notifications (for the focused screen) ask the one check, `services/FullscreenCover.qml` (`tests/test_fullscreen_cover.sh`).
It is not built while the screen is locked.
With `island.enable` off (Settings, Interface, Island) it has no chips and does not open, but peeks still show.
IPC target `island`: `toggle`, `open`, `close`, `page <id>`, `pageWith <id> <arg>`, `peek <icon> <text> <progress> <ms>` (progress 0 to 100, below 0 for no bar; ms 0 for `osd.timeout`), and the readable `state` (`rest`, `peek`, `open`), `current` (the open page, else empty) and `built`.
The peek's own IPC targets are `osd` (`show <icon> <message> <progress> <ms>`, `hide`; `koompi osd` calls it) and `osdVolume` (`trigger`, `hide`, `toggle`), with the shortcuts `osdVolumeTrigger` and `osdVolumeHide`.
Now Playing is one row, the cover with the player's app icon on its corner, the title, artist and album, then previous, play or pause, next, and under it the seek bar across the page with the elapsed and remaining time under its ends: `Space` plays or pauses, `N` and `P` skip, `Left` and `Right` (or `h` and `l`) seek 5 s while the seek bar has the focus, and with more than one player a row of tabs picks one (`island/pages/MediaPage.qml`).
With nothing playing it says "Nothing playing" and offers "Open" the last player, raising its window or starting it (`services/NowPlaying.qml`).
Its position is shelld's `mpris` anchor, subscribed only while the page shows, else the player's own reading (`services/MediaClock.qml`); `controlCenter module nowPlaying` opens it.
Lyrics are shelld's `lyrics`, subscribed only while the page shows and `island.lyrics.enable` is on (`services/Lyrics.qml`): under the seek bar at the page's own width, the current line lit and centred with the next one dimmer under it, and a click on a line seeking there; with none on the computer, one row offers "Look up online" for that track and "Always look up" (`island.lyrics.online`, also Settings, Privacy); `Y` or the button by the title hides them for the session (`L` until 2026-12-15, when `l` became vim's right).
A new track peeks its title and artist when the island is at rest and the player's window is not the focused one, once however many bars carry the chip, and never the same track twice in a row.
Day opens on the date (the day large, the weekday and "Today · W51"), then two glance tiles chosen in `island.widgets` (weather, the week, focus today, battery, the moon; the pencil swaps them; weather shows only once it is on (`bar.weather.enable`); off, it is passed over, and the pencil's list offers it with what it sends, turning it on when picked), the to-do list with its add field, and the month with event days dotted; `pageWith day calendar` puts the focus in the month, anything else in the add field.
Timer is the pomodoro and the stopwatch: `Space` starts and pauses, `R` resets, `Enter` takes a lap (`L` until 2026-12-15), `PageUp` and `PageDown` switch between them; it opens on the stopwatch only while the stopwatch runs alone.
When a pomodoro phase ends the island peeks the phase that began (focus, break or long break), once however many bars carry the chip, and on a screen with no chip, through Do Not Disturb and over a fullscreen window; no notification is sent beside it.
A notification peeks in the island as one line: the app's picture and name and its summary, the newest only, with +1, +2 for the others waiting behind it. Nothing stacks. It leaves after `notifications.timeout`, stays while the pointer is on it, and a click does its default or only action, else its `--exec`, else opens the right panel. A critical one stays; a low one goes to the list only. Under Do Not Disturb, and while the focused screen shows a fullscreen window, only the desktop's own alarms peek: a notice sent critical by the shell (`-a Shell`, the battery running out) or by a System sender (a pending update, a fingerprint to enrol). Anything else, an app's critical notice too, goes to the list unread and does not peek later; one on screen when Do Not Disturb comes on or the screen goes fullscreen leaves for the list. It waits while the island is open and behind the shell's own peeks (`island/peek/Notices.qml`, `services/notice-rules.js`, `tests/test_notice_rules.sh`, `tests/test_notice_fullscreen.sh`).
Its pages, in the order the page row shows them, are Now Playing, Day, Timer, Ask and Translate (`island/IslandPages.qml`; the design is `docs/design/island-2026-11.md`); `Tab` in Ask's field goes to Translate and `Tab` in Translate's comes back, and both show only while `policies.ai` is not 0.

**Apps and search** is one column at the screen's top left, flush against the bar's lower edge and the screen's left edge (`modules/koompi/launchpad/`, layer `quickshell:launchpad`).
The KOOMPI logo at the bar's left end is its button, whatever `policies.ai` says: a click opens the column on that logo's screen and draws the logo toggled; a click again closes it, and a click on another screen's logo moves it there.
A tap of `Super` toggles it on the focused screen as that screen's logo would (`launchpadToggleRelease`); the four-finger spread and close (the shortcuts `launchpadOpen` and `launchpadClose`), the `launchpadToggle` shortcut and IPC open the same column; every door goes through `LaunchpadState`, which takes the screen before the window is shown, so the window is never moved while it is built.
`Super+V` and `Super+.` open it on the clipboard and emoji scopes (`launchpadClipboard`, `launchpadEmoji`: the field holds `;` or `:`), the same chord again closes it, and the other one switches scope in place.
It holds the field (focused on open, "Search"), a column of apps 4 wide and 5 tall (4 tall on a screen under 1000 px), the right panel's mirror, with the most used first, and the page dots, nothing else, and it keeps that size whatever it shows.
A name takes two lines before it elides, and the chosen app's whole name, when it is cut, shows in a tip in the card's colours out of the card's far edge, level with its cell, over no other app (the grid only: the list's rows take their own second line); arrows move, `Enter` launches, `PageUp` and `PageDown` turn the page, and a swipe or the wheel pages; the selected app sits on the bar's neutral plate, with a ring in the text colour when a key put it there; icons sit on their plates, bare when the glass has gone dark under a light theme or light under a dark one.
Typing puts the ranked list where the grid and its dots were, on one fade (`elementMoveFast`, 200 ms; 100 ms with Reduce Motion), the column's edges and the field holding still; clearing the field fades the grid back.
A row is the icon, the name with the typed letters drawn heavier (never an accent colour), and a quiet second line: a file's folder and date, elided in the middle; an app's own comment; a command's group; else the kind. A name too long for one line takes a second before it elides; a file's stays on one, cut in the middle so its ending shows. A command's chord is keycaps at the right. The current row sits on the grid's plate and wears its ring, its second line in the text's colour, because the plate over glass leaves the quiet one under 4.5:1; the row under the pointer takes a lighter plate.
`Up` and `Down` move the current row, `Enter` runs it, `Right` at the end of the text or `Tab` reaches its actions, `Shift+Enter` copies a clipboard entry and `Shift+Delete` takes it out, and `Escape` puts a preview away, then clears the query, then closes.
The emoji scope is a grid 8 wide with the name of the emoji under the keys in a line beneath it; the clipboard scope is the list, text entries on two lines and pictures as a preview under their kind and size, each with a quiet mark of what it is (text, a link, a picture). A scope that finds nothing says “Nothing matches” with what was typed, less its sigil, once the answer has had half a second to come; an empty one says “Nothing here yet”. A sigil's scope is named at the field's right end; there is no footer of scopes, because "Show all" retypes the query in its sigil and so teaches it.
In the clipboard scope `Enter` pastes: the entry goes on the clipboard, the column closes, and once the shell has let go of the keyboard, the window that had the keys when the column opened has them again (Hyprland gives them to the window under the pointer while the column is open, so the shell focuses that window back) and Hyprland's `send_shortcut` gives it the paste key (`services/Cliphist.qml`, `tests/test_clipboard_paste.sh`). A terminal (WezTerm, kitty, Konsole, foot, Alacritty, Ghostty, GNOME's, herdr) gets `Ctrl+Shift+V`, its `V` by key code so a layout without Latin letters has it, because WezTerm does not paste on `Shift+Insert`; every other window gets `Shift+Insert`, which pastes the clipboard in GTK, Qt and Chromium. With no window when the column opened, or that window not back within a second and a half, the entry is copied and nothing is typed. Under the Khmer layout the paste lands, but `send_shortcut` leaves the window on the Latin group until a modifier key moves, so the first letter typed after a paste comes out Latin, and Caps Lock is lost for it too. A compositor that sends the window its real modifiers again afterwards doesn't have that, and the test holds it to it (`KOOMPI_TEST_NATIVE=1`). `Shift+Enter` and the row's Copy only copy, and the scope's foot says so in keycaps, `Enter` Paste and `Shift+Enter` Copy (`launchpad/LaunchpadPasteHint.qml`), where the emoji scope names its emoji.
A copy a password manager marks with `x-kde-passwordManagerHint` (KeePassXC, Bitwarden, 1Password, `wl-copy --sensitive`) never reaches the history: `wl-paste --watch` hands `cliphist store` the state `sensitive` and cliphist stores nothing (`tests/test_clipboard_secret.sh`).
Attached, it is the bar's own surface grown down at the left: its fill is the bar's `barSurface` every frame, a fillet where its right side meets the bar and where its foot meets the screen's edge, and it is square over the bar's hug corner: Hyprland blurs the wallpaper in under any layer more than 0.2 opaque, which replaces the bar's pixels there with the glass the bar shows, so the square reads as the bar, where a round laid on the hug's round let a hairline of wallpaper through (`modules/koompi/bar/BarHungShape.qml`, which draws the right panel too; in game mode, with the blur off, it takes the round). There is no line at the join, and the list changing height under it moves nothing, because the column does not change size.
It slides out of the screen's left edge on the right panel's entry and exit roles (`elementMoveEnter`, `elementMoveExit`), its top on the bar's edge every frame and its icons fading in behind the moving edge; with Reduce Motion it fades in 100 ms where it stands.
With a floating, hidden, bare or vertical bar, on a screen without a bar, or over a fullscreen window, it is a floating card one gap in from the corner, in the theme's colours.
`Escape` (after clearing a query), a click outside, the logo or `Super` again, launching an app or running a row, and opening the island or the right panel each close it, and opening it closes them: one surface hangs from the bar at a time (`GlobalStates.qml`; a pinned right panel is tiled, not hanging, and stays).
Its window's screen and visibility come from `LaunchpadState` and the bar there, never from the window's own `screen` (the quickshell 0.3.2 crash the island's tab hit).
The old Search names still work for binds and scripts written against them: the shortcuts `searchToggleRelease`, `searchToggle`, `overviewClipboardToggle` and `overviewEmojiToggle`, and the IPC target `search` (`toggle`, `open`, `close`, `clipboardToggle`; its `workspacesToggle` is the overview's). `searchToggleReleaseInterrupt` keeps its name: it is the wrapper below.
IPC target `launchpad`: `toggle`, `open`, `close`, `clipboard`, `emoji`, `keys` (where the keys are, each row on screen and the column's two text colours, as JSON), and the readable `opened`, `screen`, `attached`, `reveal`, `card`, `grid`, `searching`, `query`, `mode` (`grid`, `list` or `emoji`), `listed` (the fade, 0 to 1) and `frames` (frame times, recorded only with `KOOMPI_LAUNCHPAD_FRAMES=1`) that `tests/test_launcher_card.sh` reads.

**The dock** is the same role's other door, for the apps you keep and the ones running: one row along the bottom edge of the screen (`modules/koompi/dock/`, layer `quickshell:dock`).
At rest it is a tab rising from the bottom edge of each screen, the island's shape and the bar's glass upside down: a concave fillet each side where it meets the edge and round far corners, 200x14 px, a short bump, holding one short dim line, a phone's home indicator, and nothing else (`dock/DockGrip.qml`); the bar already shows the time.
It keeps to no zone, and it is the same over a window as on an empty desk (the founder, 2026-12-20: it used to sink to a 6 px sliver over a window, too short); its click target is 24 px tall from the edge.
At rest the tab is the wallpaper's own colour: the glass unsaturated, at the least tint (0.2) that keeps its grip seen at 3:1 (`DockWindow.restCut`); as it opens the row's tint and the glass's saturation come in (the founder, 2026-12-20).
With the pointer on it the tab rises to 20 px and its line grows from 40 to 56 px and brightens, on `elementMoveFast`; with Reduce Motion only the line brightens.
Qt kept the tab hovered after the pointer left once the dock had been open, so while the pointer is on the tab `dock/DockTabPointer.qml` asks `hyprctl cursorpos` where it is, every 400 ms and only then; the IPC's `lifted` says whether the tab is up.
It is not there over a fullscreen window (`FullscreenCover`), while the screen is locked, or while the apps column or the overview is open.
A click on the tab, or `Super+B` on the focused screen, grows the one shape from the tab into the row on the island's reveal (`elementMoveEnter`, back on `elementMoveExit`); with Reduce Motion the shape changes at once and the row fades.
The row is the kept apps, then a thin line, then the running apps that are not kept; a running app has a dot under its icon, the focused app a longer one in the accent. Icons are 48 px on the island's padding.
Under the pointer an icon grows to 1.4 times, half as much a neighbour away and nothing two away, up out of the row, measured from where the icons sit at rest so nothing jumps at the row's ends; its name shows above it. With Reduce Motion it lifts 4 px instead.
A click starts an app that is not running, through `LauncherSearch.launch` as the apps column does (and counts the launch), goes to the most recent window of one that is (its desk too), and, while that app has the focus, on to its window used longest ago, so clicks walk them all. A middle click opens a new window. A right click opens a menu in the global menu's rows: New Window, then Keep in Dock or Remove from Dock. A kept app dragged along the row takes its new place.
`Left` and `Right` (vim's `h` and `l`) move a ring in the text colour, starting on the focused app, `Home` and `End` go to the ends, `Enter` or `Space` goes to the app, the Menu key or `Shift+F10` opens its menu (`Up`, `Down`, `Enter` inside it), and `Escape` puts the menu away, then the dock. Going to an app, `Escape`, a click outside and opening the island, the apps column, the overview or an unpinned right panel put it back, and opening it closes each of them (`GlobalStates.qml`).
The kept apps are `island.dock.kept`, desktop ids in the user's order. The first time the dock opens with `island.dock.seeded` false it is filled once with the eight apps launched most (`DockApps.seedKept`, from the apps column's launch counts), or with nothing launched yet, a file manager, a browser, a terminal and settings, as installed. After that the order changes only by hand: an app newly among the eight most launched joins at the end while fewer than ten are kept, one the user removed (`island.dock.removed`) never comes back by itself, and an app no longer installed is not shown. `island.dock.enable` off takes the dock away.
IPC target `dock`: `toggle`, `open`, `close`, `items` and `keys`, and the readable `state` (`open`, else `tab` on the focused screen), `lifted`, `screen`, `kept` and `seeded`; `tests/test_dock.sh` drives it and `tests/test_dock_apps.sh` holds its rules.

**Overview** shows the desks in use on its screen side by side, each with its windows as tiles where they sit, and one empty slot for the next free desk, the bar's rule (`modules/koompi/overview/`, `workspace-slots.js`).
A click on a tile goes to that window and a click on a desk goes to the desk; a middle-click closes a window; dragging a tile onto another desk moves the window there and stays where you are.
Typing filters the windows by title and app, `Escape` clears the filter and then closes, and the keys are in "The bar, the list's actions and the overview by keyboard" below.
`tests/test_overview_tiling.sh`, `tests/test_overview_grid.sh` and `tests/test_overview_groups.sh` hold it.

## Entry points

A surface gets one keyboard binding, at most one pointer target, and at most one gesture.
Anything beyond that has to earn its place, because every extra way in is another thing that can disagree about the open state.

The inventory below is what exists, not what is sanctioned.
The horizontal bar and the vertical bar are alternative bars, so a given session sees one column of these, not both.

| Surface | Keyboard | Bar | Corner | Gesture | IPC |
| --- | --- | --- | --- | --- | --- |
| Assistant window | `Super+A`, again or `Escape` to close | none | none | none | yes, `intelligence` |
| Right panel (quick settings and notifications) | `Super+N` | the clock (date and time), drawn toggled while open; a dot after the time while notifications are unread | top-right | none | yes, `sidebarRight`; `controlCenter` is an alias |
| Overview | `Super+Tab` | right-click on the workspaces widget | none | 4-finger up to open, down to close | yes |
| Apps and search | `Super`; `Super+V` and `Super+.` on their scopes | the KOOMPI logo at the left end, always there, drawn toggled while the column is open on its screen | none | 4-finger spread and close | yes, `launchpad`; `search` is an alias |
| Cheatsheet | `Super+/` | none | none | none | yes |
| Dock | `Super+B`, again or `Escape` to close | none; its own tab at the bottom edge | none | none | yes, `dock` |
| App menu and Window menu | none of their own: `Super+Alt+B`, then `Enter` on the app's name or on Window | left-click the app's name, or Window, in the left section | none | none | no |
| Snap preview | none of its own, rides `Super+drag` | none | none | none | no |
| Workspace hint | none | shown under the workspaces widget on a first run; centred on the widget, which is as wide as the desks in use | none | none | no |
| Screensaver | none | none | none | none | yes, called by hypridle at 120 s idle and closed on resume; any key or pointer motion on it also closes it, and the lock replaces it |
| Island | `Super+M`, and straight to a page: `Super+Alt+C` calendar, `Super+Alt+D` to-do, `Super+Alt+T` timer, `Super+O` Ask; inside, `Ctrl+1` to `Ctrl+5` pick a page, `Ctrl+Tab` and `Ctrl+Shift+Tab`, or `Left` and `Right` (vim's `h` and `l`) outside a text field, step through them, `Escape` closes; on the Day page `j` and `k` walk the to-do list and `h` `j` `k` `l` the month | with `island.tab` on, the tab under the bar's centre toggles it; the media chip and the timer chip, right of the workspaces: a 250 ms rest opens their page unfocused, a click on either opens its page held and a second click closes it (with `island.enable` off the timer chip's click starts and pauses the pomodoro) | none | none | yes, `island` |
| Update badge | none | its own glyph, no count, left of the status cluster (layout, Wi-Fi, battery) while updates are pending; click opens the updates popup (count, last check, Update now, Check again), click again or outside closes it, middle-click rechecks | none | none | no |

The update badge is deliberately not part of any panel button: it used to sit inside the one that opened the right sidebar, and a click aimed at the panel could start a system upgrade.
It is its own item with its own hit area, shows a glyph and never a count, and the upgrade runs only from the popup's Update now button, which opens a floating terminal running `koompi update` through Hyprland's Lua `hl.dsp.exec_cmd`.
A bar popup hangs under the widget it belongs to and is clamped to the screen the bar is on, so the updates popup near the far right ends at the screen edge instead of running off it.
A bar popup is cut from the bar as its menus are: a `quickshell:barMenu` layer in the bar's fill for the band of screen it covers (`BarCutFill`), in the bar's scheme, with a hairline in the scheme's separator and no shadow.
Its text is the scheme's main and quieter text, its buttons are neutral plates (the action the denser), never the accent, and it hangs a tiled window's gap below the bar. The first-run workspace hint is one of them.

The menus that hang from the bar itself, the app's own (File, Edit, View), the App and Window menus the shell adds (`GlobalMenuPopup.qml`), About's card and the tray's list of apps (`SysTrayList.qml`), are cut from the bar's glass.
They take the bar's tone and tint, and its text colours, flipped as well: when the bar turns to dark text on light glass over a bright wallpaper, its menus turn with it.
They are layers (`quickshell:barMenu`), not popups of the bar, because Hyprland blurs a layer from the wallpaper, as it blurs the bar, and a popup through the window under it; as a popup the same tint over a white window came out a different colour from the bar.
Each is the bar's own surface as the bar draws it, every frame of its fades (`BarCutFill`, flush), never a tint of its own, so there is no line where it meets the bar; a submenu takes the same.
The bar's tint is the least that keeps its text at 4.5:1 over the strip of wallpaper under it (`BarTone`); while a menu, the tray list, the attached island or the apps card hangs from it, that tint has a floor at what the hanging surface's text needs over its own band (`BarFloor`), so a menu over a band much brighter than the strip still keeps 4.5:1, and the bar and the menu rise and fall together on the bar's fade, with no line where they meet.
A solid bar gives its menus its solid colour, and a bar drawn with no background still gives them that colour.
The top level sits flush under its title, with the border row on the shared edge outside the surface; a submenu opens beside its entry and turns to the left of it where the screen ends.

The tray's app menu is cut from the tray list it hangs from: the same glass in the bar's colours, the bar menus' corner and hairline, no shadow.
It is an xdg popup, which Hyprland blurs through the window under it, so its tint is the least that keeps its faintest text at 4.5:1 over white under light text or black under dark, never under the list's own.
A selected entry in any bar menu sits on the bar's veil (`elementActive`), as the tray list's rows do, and keeps the bar's text.
The tray list's Pin and Menu tips open beside their row, past the list's far side; a scroll hint's tip opens away from the bar.

The bar's right end reads, left to right: the tray, the mode lights (recording, microphone in use, mic muted, keep awake, Do Not Disturb, dictation), the update glyph, the input source, Wi-Fi, the battery as a glyph with its percent, and the clock, the date before the time.
Night light and a muted speaker have no light of their own: the screen and the silence show them, and their switches are in the panel.
What is playing and a running pomodoro sit beside the workspaces instead, as the island's chips, hung off the strip's right side so the workspaces stay at the true centre.
Every one is its own hit area, and every one answers a click; a glyph that only shows a tooltip reads as broken.
The clock opens the right panel. It carries the unread dot after the time, in a place kept while the dot is away, so the bar does not shift when a notification arrives; Do Not Disturb has its own mode light and hides the dot. Wi-Fi opens it with the network list dropped down, the battery on its battery page, and the microphone-in-use light on the sound list; a second click closes it.
The input source moves to the next layout, as `Super+Space` does. The other mode lights turn their mode off, and the recording light stops the recording.
No strip-wide section takes a click: the right section of the horizontal bar, and both the top and bottom sections of the vertical bar, are `acceptedButtons: Qt.NoButton`, which leaves them hover and scroll-to-change-volume or brightness, wheel behaviours that survive it.
The vertical bar has the same wiring: the clock is the button in the middle group and carries the dot.
Text on the bar reaches 4.5:1 against the bar over the worst wallpaper pixel (`tests/test_bar_contrast.sh`); that does not hold with `bar.showBackground` off.
A button whose panel is open sits on the bar's veil under the bar's own text.
The bar's graphics take its accent and error: media's wave and a running pomodoro the accent, a resource past its warning, low battery, recording and dictation the error.
The recording light pulses down to the dimmest at which it still keeps 3:1 on the faintest ground its bar may be (solid or glass, either tone), never under 0.65; on a bar where only full keeps 3:1 (light, flipped) it stays lit.
Low battery and dictation also have their own glyphs, so neither rests on colour.
Each graphic reaches 3:1 on the faintest ground the bar may show (`tests/test_bar_widgets_scheme.sh`), except the flipped tone in light mode until `BarScheme.other` steps its accent and error toward the ink.

Every app gets a menubar as a Mac's, whether or not it exports one (`AppWindowMenus.qml`): the bold name, then the app's own titles, then Window, before the app's Help when it has one.
An app that exports nothing gets the shell's File, Edit, View and Help around Window (`AppPlainMenus.qml`) and reads `Kitty  File Edit View Window Help`; an app that exports its own gets no title of ours but Window, so Dolphin reads `Dolphin  File Edit View Go Tools Settings Window Help` and Files reads `Files  File Edit View Go Window`.
The plain menus send the app a chord, shown beside each entry, letters and digits by key code, once the menu has let go of the keyboard and the window has it again (Cliphist's wait): File is New Window (the app's desktop entry launched again, absent without one) and Close Window (`Super+Q`); Edit is Undo, Cut, Copy, Paste and Select All on `Ctrl`; View is Zoom In, Zoom Out and Actual Size on `Ctrl+=`, `Ctrl+-` and `Ctrl+0`; Help is Keyboard Shortcuts, which opens the cheatsheet (`Super+/`).
A terminal, which is a desktop entry in TerminalEmulator, a class the clipboard paste counts as one (herdr's included), or a window no desktop entry claims, gets Edit as Copy and Paste alone on `Ctrl+Shift+C` and `Ctrl+Shift+V`, because in a shell `Ctrl+Z`, `Ctrl+X` and `Ctrl+A` are not Undo, Cut and Select All; kitty zooms on its own `Ctrl+Shift+=`, `Ctrl+Shift+-` and `Ctrl+Shift+Backspace`.
As with the clipboard's paste, under the Khmer layout the chord lands but leaves the window on the Latin group until a modifier key moves.
The bold name is the App menu: About the app (its icon, name, the package's version and the entry's description, in a card under the name), Hide (its windows to the put-aside scratchpad `Super+S` shows), and Quit last after a separator, which closes every window of the app on every desk.
Window holds the focused window's actions, fullscreen, float, pin, move to workspace and close, then the app's windows by title, the focused one checked, and taking one focuses it.
An app that exports its own Window title gets ours merged into it, above a separator, so there is never a second Window.
Left-clicking the name, the icon or the title opens the App menu, and clicking again closes it; with any menu up, pointing at another title, the name included, opens that one.
That is a click on a dedicated item, which is what the left section's `acceptedButtons: Qt.NoButton` reserves clicks for, so the section itself still opens nothing.
Right-click on the identity stays free, and the menus take no keyboard binding of their own and no gesture: from the keyboard they are the bar's, `Super+Alt+B` and then `Enter` on the app's name or a title (see "The bar, Search's actions and the overview by keyboard").
Each window action shows the bind that does the same thing, which is the only place the window binds appear outside `Super+/`.
Every output's bar shows the focused app's name and titles, dimmed on the outputs that do not have the focus and still clickable; with nothing focused each shows its own biggest window, as a label.
They exist on the horizontal bar only, because the vertical bar shows no window identity to hang them off.
`windows.actionsMenu` turns the Window title off, default true.

While an app is starting, the same identity answers for it, so Enter is never met with nothing.
Its icon and name show over "Opening…" and pulse, from the moment of the launch until a window of that app maps or 8 s have passed, and then the identity is the focused window again.
A window counts as the app's when it is the launched process, when its class resolves to the same desktop entry (`dolphin` on xcb and `org.kde.dolphin` on Wayland are one), when it carries the entry's `StartupWMClass`, or when its class is what was launched; it has to be a window that first showed up after the launch began, however late the shell heard of the launch.
An app that raises the window it already has maps nothing, so the focus landing on a matching window ends the launch too.
A window ends one launch for as long as it exists, and one focus move ends one, so starting an app twice shows "Opening" until its second window arrives.
Several launches at once, which is how session restore starts its apps, are kept up to eight, the oldest forgotten first, and the bar shows the newest one still waiting.
Each ends at its own window in whatever order the windows come, and one that never maps ends at its own 8 s without holding another up, though while it is the newest the bar keeps showing it.
An app that runs in a terminal is not announced at all, because its window is the terminal's.
The apps column, Now Playing's Open button and a restored session tell the shell themselves, through `LauncherSearch.launch`.
A key bind tells it through `koompi-launch`, which makes one background `qs ipc call launch begin` and never waits for it.
While it shows, the focused window's menus and actions step aside, because they belong to the window being left, and the identity is not a click target.
The pulse dims the icon and the name and never the "Opening…" line, and never below 70% opacity, which keeps the name at 4.5:1 contrast on the dark and the light palette; Reduce Motion holds that dimmest state instead of pulsing.
With no window on the desktop the identity reads "Desktop" and nothing under it, because the bar's centre already shows the workspace.

The snap preview takes no input path at all.
`Super+drag` already moves a window, and `keybinds.lua` gives that same chord a second, `transparent` bind carrying `quickshell:snapPreviewDrag`, so the shell learns when a drag starts and ends without the drag itself changing.
While one is running, pushing the pointer into a screen edge draws the rectangle the window will take, and releasing puts it there: a side gives a half, a corner a quarter, the top edge the whole usable area.
The bottom edge alone does nothing.
The threshold is 24px, small enough that dragging a tiled window to the far edge to swap it with the window there still reads as a swap rather than a snap.
Nothing new is added to the pointer, the wheel, or any gesture, and the preview window carries an empty input mask so it cannot take a click even while it is up.
`windows.snapPreview` turns it off, default true; with it off the global shortcut is never registered and the bind above dispatches into nothing.

The first-run workspace hint deliberately does not take the workspaces widget's right-click, which belongs to Overview, or its wheel, which steps workspaces.
It is dismissed by its own button and by nothing else, so no existing click, drag, or key changes meaning while it is up.
`windows.workspaceHelp` turns it off, default true.

This matters more for the right sidebar than the count suggests.
Opening it runs `GlobalStates.onSidebarRightOpenChanged`, which times out the notification on screen and any waiting behind it; nothing peeks while the panel is open.
A notification counts as read once it has been seen, so the unread count is zeroed only after the panel has stayed open for one second; closing it sooner leaves the count and the badge as they were, and an accidental open costs nothing.
No notification is discarded by either step: `Notifications.markAllRead()` only sets `unread` to zero, and `timeoutAll()` only takes notifications off the screen.

## Edges

The right edge belongs to system state, and the left edge opens nothing.
An edge never opens something from the other side.

| Edge | Opens | Live by default |
| --- | --- | --- |
| Top-left corner, 250x5 px | nothing; scrolling in it changes the brightness, and with `sidebar.cornerOpen.valueScroll` off there is no left corner at all | yes |
| Top-right corner, 250x5 px | right sidebar | yes |
| Bottom corners | same, mirrored | no, `sidebar.cornerOpen.bottom` defaults to false |

Corner activation as a whole is `sidebar.cornerOpen.enable`, default true, and only the corner pair matching `cornerOpen.bottom` hosts a hot corner.
A corner window exists only while it has a job: drawing the fake screen rounding (`appearance.fakeScreenRounding`), or hosting its hot corner.
The jobs are independent, so the hot corners work with the rounding off, and there each corner window is exactly its 250x5 region.
Under a fullscreen window the hot corners are off, and so is the rounding unless `fakeScreenRounding` is 1 (always); a fullscreen window in a shown special workspace counts, as it does for the island.
A corner fires on a push: the pointer has to move inside the corner window after entering it, and it fires once per visit, so a pointer that crosses the last two pixels in more than one move does not open the sidebar and shut it again.
Entering the window, or finding the pointer resting in it when a sidebar closes or the window appears, does not fire it, so a sidebar closed over IPC or with `Escape` stays closed.

## Gestures

| Gesture | Action |
| --- | --- |
| 3-finger swipe | move window |
| 3-finger pinch | fullscreen |
| 4-finger horizontal | switch workspace, walking the desks in use and one empty desk past the last |
| 4-finger up | open the Overview |
| 4-finger down | close the Overview |
| 4-finger spread | open Launchpad |
| 4-finger close | close Launchpad |

Launchpad is bound as separate open and close gestures rather than one toggle, so repeating the same motion never flaps it shut.
Hyprland's own direction names are inverted here: `pinchin` fires when the fingers move apart.

## Keyboard map

Only the primary bind is listed.
Many shell binds have a second copy guarded by `qs ipc call TEST_ALIVE ||` that runs a standalone fallback when Quickshell is not up, which is a redundancy mechanism rather than a separate binding.

### Shell surfaces

| Keys | Action |
| --- | --- |
| `Super` | your apps, and the search |
| `Super+Tab` | Overview |
| `Super+A` | the assistant window |
| `Super+N` | right sidebar |
| `Super+,` | dismiss the notification on screen and the ones its +N counts (they stay in the right panel's list); a critical one behind it comes back |
| `Super+Shift+,` | dismiss it and anything still waiting, a critical one included |
| `Super+Alt+,` | do what the notification on screen offers: its default action, else its first, else its `--exec`; then it is dismissed |
| `Super+V` | clipboard history: `Enter` pastes the entry into the app you were in, `Shift+Enter` only copies it |
| `Super+.` | emoji |
| `Super+/` | cheatsheet |
| `Super+K` | on-screen keyboard |
| `Super+M` | the island |
| `Super+B` | the dock: your kept and running apps in one row at the bottom |
| `Super+Alt+C` | the island's Day page, the month focused; again closes it |
| `Super+Alt+D` | the island's Day page, the to-do field focused; again closes it |
| `Super+Alt+T` | the island's Timer page; again closes it |
| `Super+O` | the island's Ask page, cursor in the field; `Tab` goes to the Translate page and back |
| `Super+J` | bar |
| `Super+Alt+B` | the bar takes the keys, on the app's first menu title; again, or `Escape`, gives them back |
| `Ctrl+Alt+Delete` | session menu: every tile is labelled; Shut down, Restart and Restart to firmware setup count down ten seconds first, and Escape or any other key cancels |
| `Ctrl+Super+T` | wallpaper selector |
| `Ctrl+Super+Alt+T` | random wallpaper |
| `Ctrl+Super+Shift+D` | light/dark mode |
| `Ctrl+Super+R` | restart the shell |
| `Super+Alt+F1` | virtual machine mode, every key passes through until pressed again |

Clipboard and emoji are scopes of the apps column, not of Overview.
Each chord closes the column only from its own scope, which is what makes `Super+V` then `Super+.` switch scope instead of toggling the column shut.

### Window

| Keys | Action |
| --- | --- |
| `Super+drag` | move, and drop into a screen edge to take that half |
| `Super+right-drag` | resize |
| `Super+arrows` | focus in direction |
| `Alt+Tab` | back to the window used before, on any workspace |
| `Alt+Shift+Tab` | next window on this workspace |
| `Super+Shift+arrows` | move in direction; at the screen's edge onto the next screen, a floating window too (`window_move` in `hypr/hyprland/lib/init.lua`) |
| `Super+Q` | close |
| `Super+Shift+Alt+Q` | force quit |
| `Super+D` | maximize |
| `Super+F` | fullscreen |
| `Super+Alt+F` | fullscreen spoof |
| `Super+P` | pin |
| `Super+Alt+Space` | float or tile this window |
| `Super+Shift+Space` | stacking or tiling desktop |
| `Super+;` and `Super+'` | split ratio |
| `Super+Alt+1..0` | send to workspace |
| `Super+Shift+PageUp/PageDown` | send to workspace left/right |
| `Super+Alt+G` | group this window with others as tabs, or ungroup it |
| `Super+Alt+arrows` | move this window into the group in that direction |
| `Super+Shift+G` | pull this window out of its group |
| `Super+Alt+]` and `Super+Alt+[` | next and previous tab of the group |

A group is several windows in one tile.
The group chords sit on `Super+Alt` and `Super+Shift+G` (`hyprland/keybinds_groups.lua`).
The tab strip is Hyprland's groupbar, coloured from the fixed palette (`group` in `matugen/templates/hyprland/colors.lua`, shape in `hyprland/groups.lua`): the tab on show is raised (`surface_bright`) with its title in `on_surface`, the others are a quiet surface, and the group's border is the green (`primary`).
The bar's app identity ends with `· 2/3` after the title while the focused window is in a group (`ActiveWindow.qml`, read from the window's `grouped` list, which the shell daemon already refetches on `togglegroup`, `moveintogroup` and `moveoutofgroup`).
The overview draws a group as one tile, the tab on show, with a badge counting its tabs; typing a filter matches every tab's title.

There is no app switcher: the overview (`Super+Tab`) is where a window is picked, and `Alt+Tab` draws nothing (`keybinds.lua`).

`Alt+F4` is caught and answered with a notification pointing at `Super+Q`, and is left non-consuming so Windows VMs still receive it.

### Workspace

| Keys | Action |
| --- | --- |
| `Super+1..0` | focus workspace by its fixed number; the bar then shows it |
| `Ctrl+Super+Left/Right` | focus workspace left/right |
| `Super+PageUp/PageDown` | focus workspace left/right |
| `Super+scroll` | focus workspace left (scroll up) or right (scroll down) |

Number binds are duplicated on raw keycodes and on the keypad, because some layouts report number keys as other characters.

### Utilities

| Keys | Action |
| --- | --- |
| `Print` and `Super+Shift+S` | screen snip: drag a region, or take the whole screen from its toolbar |
| `Shift+Print` | whole screen, saved to Pictures/Screenshots and copied, with a notification |
| `Ctrl+Print` | the same, silently |
| `Super+Shift+A` | region to image search |
| `Super+Shift+X` | region to text, OCR |
| `Super+Shift+T` | translate screen content |
| `Super+Shift+C` | pick colour |
| `Super+Shift+R` | record region |
| `Super+Shift+Alt+R` | record screen with sound |
| `Super+Space` | switch keyboard layout, EN and KM; on the lock screen too |
| `Super+-` and `Super+=` | screen zoom |
| `Ctrl+Super+=`, `Ctrl+Super+-` and `Ctrl+Super+0` | display scale of the screen in use: one step larger, one smaller, back to the recommended one |

### Media

| Keys | Action |
| --- | --- |
| `Super+Shift+P` | play or pause |
| `Super+Shift+N` | next track |
| `Super+Shift+B` | previous track |
| `Super+Shift+M` | mute output |
| `Super+Alt+M` | mute microphone |

The `XF86Audio*` and `XF86MonBrightness*` keys carry the same actions and are marked `locked` so they work on the lock screen.

### Session

| Keys | Action |
| --- | --- |
| `Super+L` | lock |
| `Super+Shift+L` | sleep |
| lid close | lock, unless an external monitor is attached; suspend stays with logind and Keep awake still blocks it |
| power key, a tap | the session menu, as `Ctrl+Alt+Delete` opens it; a second tap closes it. Locked, a tap does nothing. logind ignores a tap (the `koompi-sysdefaults` drop-in), so a tap never powers off; holding the key down for a few seconds still forces the power off, in the firmware |
| `Ctrl+Shift+Alt+Super+Delete` | shut down |

### Scratchpads

| Keys | Action |
| --- | --- |
| `Super+`` ` `` | terminal |
| `Super+Shift+D` | Discord |
| `Super+H` | WhatsApp |
| `Super+T` | Telegram |
| `Super+S` | any window you put aside |
| `Super+Alt+S` | send this window to that scratchpad |

One pattern for all of them. Each app lives on its own special workspace, floating, centred, 70% x 70% of the screen (one rule block in `rules.lua`, one script, `toggle_app_scratchpad.sh`).
Telegram is the one exception in shape: it sits down the left 58% of the screen and whatever it opens takes the right 42% (`rules_telegram.lua`).
The first press starts the app if it is not running and shows it; the next press hides it and focus goes back to the window you had.
On any desk the press shows it over that desk, so it follows you; it never tiles, and closing the app only means the next press starts it again.
`Super+S` is the same toggle for the shared "put aside" workspace; windows sent there keep their own size.
`Ctrl+Super+S` did the same as `Super+S` and is gone.

### Apps

| Keys | Action |
| --- | --- |
| `Super+Return` | terminal |
| `Super+E` | file manager |
| `Super+W` | browser |
| `Super+C` | code editor |
| `Super+X` | text editor |
| `Super+I` | settings |
| `Ctrl+Shift+Escape` | task manager |

App binds are the one group that may grow, because they name what the user installed rather than what the shell owns.
Anything opened as a scratchpad is a shell surface; see Scratchpads above.

Every app bind, and every launch from the apps column, Now Playing's Open button and a restored session, goes through `koompi-launch`, which starts the app as its own `app-<id>-<n>.scope` in the user manager's `app.slice` with the session environment intact.
That is what lets `systemd-oomd` kill one app under memory pressure instead of the whole session, because the login session's scope that holds Hyprland and the user manager's `session.slice`, where the shell runs as `koompi-shell-<n>.scope`, are never candidates.
A bind for something the session cannot lose keeps `hl.dsp.exec_cmd` and stays out of `app.slice`.

`koompi-launch` also tells the running shell what is opening, in one background call before it starts the app, so the bar's app identity can say "Opening" until the window maps.
The call names the launch id, the program that will own the window (for `launch_first_available.sh`, the candidate it will pick), the pid, which `exec` keeps, and the time the launch began, so a terminal whose window maps before the call has reached the shell still ends it.
A shell surface that already told the shell passes `--registered`, and a launch inside a terminal says nothing, because its window is the terminal's.
No shell running is silent, and any other failure is a line in the journal under `koompi-launch`.

Qt apps run on Wayland: the session default in `hyprland/env.lua` is `wayland;xcb`, so only a Qt app without a Wayland plugin falls back to X11.
The shell itself runs with `QT_QPA_PLATFORM=wayland` and passes it to what it starts, so `koompi-launch` turns an inherited bare `wayland` into `wayland;xcb`, and such an app still starts from the apps column, Now Playing's Open button and a restored session.
A Qt app's menus are in the bar on either platform, however it was started.
On X11 Qt registers its menubar with the bar's registrar.
On Wayland, Qt 6.10 and later only export it on the app's own D-Bus connection, and hide the menubar in the window, so the global menu daemon finds it there by the focused window's process (`globalmenu/core/src/qtmenu.rs`).
Chrome and Electron export theirs only to a compositor offering KDE's appmenu protocol; `plugins/koompi-appmenu` offers it and tells the registrar (`RegisterSurfaceMenu`), so they need a start after the plugin loads.
A window rule for a Qt app has to match its class on both platforms, because the same app reports `kdialog` on xcb and `org.kde.kdialog` on Wayland.
A restored session matches a window to its app by desktop entry, not by class (`TaskbarApps.appKey`), so a saved `dolphin` claims the window that `org.kde.dolphin` opens.
A class with no entry to find (`kdialog`, `kdeconnect.app`) matches by its name without KDE's `org.kde.` prefix.
A window that reports no class has no entry: looking an empty class up answers with an arbitrary app, so Now Playing and the restored session's window match skip the lookup.
A restored session skips a saved window whose entry is `NoDisplay`, such as `kdialog`, which opens nothing when started bare, as it skips one with no entry.

### Kiri

Kiri's voice binds live in `dots/.config/hypr/custom/keybinds.lua`, which is user-owned and never overwritten by an update.
The migration `sdata/migrations/*-custom-keybind-descriptions.sh` brings the descriptions of the shipped lines in an existing copy up to the current wording: it rewrites only a line that is still exactly as KOOMPI shipped it, after a backup under `~/.local/state/koompi/backups/`, and leaves an edited or deleted line alone.

| Keys | Action |
| --- | --- |
| AI key, `Super+Shift+code:201` | English dictation |
| AI key with Alt | Khmer dictation |
| `Super+Shift+K` | Khmer dictation |
| `Super+Escape` | cancel dictation |
| `Super+Alt+K` | Kiri settings |

## The quick settings

The machine's switches head the right panel (`Super+N`, layer `quickshell:sidebarRight`), above the notifications.
The panel is cut from the bar, as the island is: one flat fill in the bar's tone (the bar's glass at the band's tint over a blur that reaches 0.2 alpha, or the bar's solid surface), a 1 px separator edge, text in the bar's text colours, and the accent only on something that is on. With no horizontal bar on its screen it takes the theme's bar colours under the same names.
There is no separate Control Center window and no `Super+Alt+N`.
The `controlCenter` IPC target (`toggle`, `open`, `close`, `module <name>`) and the `controlCenterToggle` global shortcut are aliases that open this panel; `module` takes `wifi`, `bluetooth`, `sound` or `power` (expands that row's list) or `display`, `battery` or `edit` (opens that page over the panel); `nowPlaying` opens the island's Now Playing page instead.

The head is a grid of tiles, two to a row, same height, each with an icon, a name and one status line: Wi-Fi | Bluetooth (only with an adapter), Sound | Power profile (only where power-profiles-daemon runs), Do Not Disturb | Keep awake, Night Light | Dark mode, then the optional modules in the order of `controlCenter.extraModules`, left to right.
The grid shows four rows of tiles, three on a screen under 1000 px tall; the tiles past them fold behind one row that shows their icons (a lit one in the accent) and "N more". Clicking it, or Enter or Space on it, shows them and it reads "Show less"; closing the panel folds them again.
Below the grid: the Brightness and Volume sliders, one line each (a sun or a speaker, the bar, the percent; the names are their accessible names), then Battery (only on battery hardware) as a full-width row.
The notifications take the rest of the panel, and at least a third of it when they need that much, and scroll in their own list; the quick settings scroll only when they do not fit above that.
Edit is the pencil in the panel's header, left of pin, settings and power.
What is playing is not here; it is the island's Now Playing page.
A tile that is off has an outline icon on a disc. A tile that is on has a plate a step lighter (darker on light glass), its icon filled in the accent in a square of the panel's own fill, and its status line says On or Off: no tile is an accent plate.
A tile with choices (Wi-Fi, Bluetooth, Sound, Power profile) opens a list when its body is clicked: the list spans the full width under that tile's row and pushes the rows below down, one open at a time.
On those tiles the icon disc is the on/off switch (Wi-Fi, Bluetooth) or the mute switch (Sound), with its own hit area and focus; Power profile has no switch.
Wi-Fi lists networks (a password prompt when needed), Bluetooth lists devices to connect or disconnect, Sound lists outputs, then one row for each app playing now (its icon mutes it, its slider sets the volume of every stream it plays, Left and Right step it, Space mutes it), then inputs, and Settings > Sound shows the same rows under Output; Power profile lists modes.
Wi-Fi, Bluetooth and Sound end their list in a "More settings..." link that opens that Settings page through `koompi-settings <page>`.
A tile with no choices flips on click.
The one-shot captures (screen snip, colour picker, identify music, on-screen keyboard) are not here; they have keys and are commands in the apps column's search.

Keys: the arrows move across the tile grid in two dimensions and on past the sliders into the notifications; Tab walks the panel in order and reaches a tile's switch disc, where Space flips it; Down from the last row of tiles reaches More, and Enter or Space there shows or folds the rest; the focused control wears a ring in the panel's text colour while the panel has the keys; Enter on a tile with choices expands it, the arrows move inside the list, Enter picks.
Escape folds the open list first; a second Escape closes the panel.
Display, Battery and Edit open as pages over the panel, and Escape or Back returns.

Edit lists every optional module with Shown or Hidden: Screen recording (on while a recording runs), Game mode, Power profile, Mic noise reduction (EasyEffects), Cloudflare WARP, Anti-flashbang and Audio input.
The choice is `controlCenter.extraModules`, seeded once by `sdata/migrations/*-control-center-modules.sh` from the types in the user's stored `sidebar.quickToggles.android.toggles`.
`tests/test_control_center.sh` drives all of this with real keys in a nested Hyprland.

## Displays

Settings, Displays changes one monitor at a time through `koompi-displays` (`dots/.local/bin/`), which talks to Hyprland only with `hyprctl eval` and writes `~/.config/hypr/monitors.lua` only when a change is kept.
With two or more displays on, the page starts with one choice, Extend or Mirror; Mirror shows the main display on the others, the one Position is measured from: the built-in screen when there is one, else the first Quickshell lists.
A display that mirrors shows only its name and brightness; Extend puts it back, right of the rest.
Each display has Resolution (its own size, marked "Best for this display", and up to four more of its shape, at least 1024 wide; the refresh rate follows, the one it had if offered, else the highest), Scale, Refresh rate, and, on an external display, Rotation (Standard, 90°, 180°, 270°).
Every change switches at once and asks "Keep this ...?" in the one bar under the row that made it; Revert, or 15 seconds without an answer, puts the old one back (the countdown runs in the tool, so closing Settings does not stop it), and only one change waits at a time.
A kept change is saved under that display's own `desc:` rule, mirror and rotation included, so another monitor that later uses the same port keeps its own.
Hyprland 0.57.2 keeps a mirror through a rule that leaves `mirror` out, so the tool ends one with `mirror = ""`.
Scale lists only the 1/120 steps Hyprland keeps as they are and that leave at least 1024x640, marks the default as Recommended, says what each looks like, and moves the displays right of or below the scaled one so they still touch; a new resolution or rotation moves them the same way, and a resolution the scale does not divide into whole pixels takes the nearest scale that does.
The default is what a display gets until a rule names it (`hypr/hyprland/display_scale.lua`): the scale that makes its text as big, from where a screen its size is usually seen, as on a 27-inch 1440p monitor at arm's length, and never less than Hyprland's auto, which goes by pixel density alone and gave a 40-inch 4K screen 1. A laptop or a desk monitor keeps what auto gave it; a 40-inch 4K gets 150%, a 55-inch TV 200%.
A display that reports no size (many HDMI adapters, every projector) gets 100%, or 150% from 4K up: auto divides by the size, and gave a 1080p one 200%, a 960x540 desktop.
Until a rule names its mode, a display runs its preferred size at the fastest refresh that size offers, never another size: on Intel the TV timings, 1080p at 60 among them, go out as limited-range colour, which a monitor that ignores the signal shows washed out, and a faster rate of the same size is no TV timing.
The same file places a laptop's one other display above the laptop's own screen, centred, with that screen right under it, until a rule places it; a saved pair whose places overlap or leave a gap, which happens because the laptop's saved place is the one it had beside the display it was last arranged with, is put the same way.
`Ctrl+Super+=` and `Ctrl+Super+-` step the display in use through the scales Settings lists, and `Ctrl+Super+0` goes back to the default (`koompi display scale up|down|reset [monitor]`, `koompi-displays-scale`); the step is the same change as Settings', saved at once with no question, and the percentage shows in the island. Two displays that stand one above the other, centred, stay so through a change of scale, resolution or rotation.

## Super on its own

The apps column opens when `Super` is *released*, which makes every other `Super` chord ambiguous until the release arrives.
The resolution is that pressing anything else while `Super` is held cancels the pending toggle.
Hyprland spells this `binditn = SUPER, catchall`, which `hl.bind` rejects, so `keybinds.lua` wraps `hl.bind` and gives every `Super` chord a companion bind carrying `quickshell:searchToggleReleaseInterrupt`.

Two rules follow, and both have been got wrong before.

The wrapper must stay installed for the rest of the config, including `custom/keybinds.lua`, or a user's own `Super` chord opens the apps column on release.

The only chord exempt is `Super`'s own keysym, `SUPER_L` and `SUPER_R`, because that press is what arms the toggle.
Mouse buttons are not exempt.
`Super+drag` is a chord like any other, and exempting it left the toggle armed for the whole drag, so letting go of `Super` opened the launcher over the window just moved.

## Panel contract

One surface, one owner of its open state, one focus grab, and keyboard focus only while open.

A closed surface does not exist.
`LazySurface` in `modules/common/` builds a surface's window the moment its open flag turns on and releases it `keepWarm` after the flag turns off, two minutes unless the surface says otherwise, so open, close, open inside that time is one instance.
The `IpcHandler`, the `GlobalShortcut`s and the state stay in the always-built `Scope` beside it, which is why keys and IPC still work with no window, and code outside the window reaches it as `surface.item`, never by an id inside it.
A window built while its flag is already on never saw the flag change, so what it does when opened it also does from `Component.onCompleted`.
The apps column, Overview, the cheatsheet, the right panel, the island, the session menu, the screensaver, the tour, the polkit prompt, the screen translator and the Settings window are built this way.
Settings is hosted by the shell: `koompi-settings` asks the running shell over IPC (`settings toggle`, or `settings page <name>`), and only when that call fails does it start the standalone `settings.qml`, which hosts the same `SettingsContent`.
Each of them but the polkit prompt reports `built`, whether its `LazySurface` holds an instance, and `tests/test_lazy_surfaces.sh` reads it while the surface is closed, open and just closed.
The polkit prompt is left out of that test because its agent registers on the system bus.

The shared mechanism is the `GlobalFocusGrab` singleton in `services/`.
A surface calls `addDismissable` when it becomes visible and `removeDismissable` when it stops, and closes itself on the singleton's `dismissed` signal.
A surface that should be inside the grab but must not be closed by a click outside, such as the bar and the on-screen keyboard, registers with `addPersistent` instead.
The grab covers the persistent windows too once the keyboard is inside a dismissable window, or none of them takes the keyboard, and `focusIn` decides that by climbing from the window's one focused item to its content item, in a window that has the keyboard (`Window.active`): Qt reports a focused item in a window without it, and the persistent windows let in then took the keyboard from the island (2026-12-07).
It must never visit every item below the content item: a binding depends on everything it reads, so a walk reruns for each item added while a window is built, and a cheatsheet built on open stayed blank for 8 s with the main thread pinned.
`tests/test_grab_binding.sh` checks the list against the old walk and the cost of a cold open; a click outside, which needs a pointer, is not in it.
`LaunchpadWindow.qml` and `OverviewPanel.qml` are the reference implementations.

Conformance as of 2026-07-30:

| Surface | Grab | Keyboard focus |
| --- | --- | --- |
| Overview | dismissable | gated on `overviewOpen` |
| Right sidebar | dismissable unless pinned | gated on `sidebarRightOpen`, and after a click while pinned |
| Wallpaper selector | dismissable | gated on `wallpaperSelectorOpen` |
| Bar popups | dismissable in click mode (`bar.tooltips.clickToShow`); a hover popup is outside the grab | `None`, except one opened by `Enter` from the bar's keys: `OnDemand` until it closes, its first button focused |
| Bar keys (`Super+Alt+B`) | own `HyprlandFocusGrab` over the bar, resting while a bar menu holds its own | `OnDemand` while the bar has the keys |
| Cheatsheet | dismissable | gated on `cheatsheetOpen` |
| Island | dismissable while held; open on hover or peeking it is outside the grab | `OnDemand` while held open (`islandOpen`), else `None`; a peek lets the pointer through (an empty input mask), but a notice's, which a click opens, takes it on its card |
| On-screen keyboard | persistent, correctly | commented out |
| Global menu | own `HyprlandFocusGrab` over the bar and every open menu layer | bar takes focus only while a menu is open or it has the keys; each menu layer `OnDemand` |
| About card | own `HyprlandFocusGrab` over the bar and the card | `OnDemand` while it is up |
| Snap preview | none needed, empty input mask | `None` |
| Workspace hint | none, dismissed by its own button only | `None` |
| Launchpad | dismissable once its window is mapped | `OnDemand` while open (`launchpadOpen`), else `None` |
| Dock | dismissable while open; its window is mapped at rest for the tab | `OnDemand` while open on its screen (`dockOpen`), else `None` |
| Intelligence window | none: its scrim takes every click outside the card and closes it, and `Escape` closes it too | gated on `intelligenceOpen`, `Exclusive` |
| Region selector | none, modal capture surface | unconditional `OnDemand` |
| Screen translator | none, modal capture surface | unconditional `OnDemand` |
| Session menu | none, modal | `Exclusive`, loader-gated |
| Tour | persistent, deliberately | gated on `tourOpen` |

An unconditional `OnDemand` is not by itself a bug: a layer surface whose `visible` is gated on its own flag has no surface to focus while closed.
`OnDemand` is also the correct value rather than `Exclusive`, because since Hyprland 0.49 `Exclusive` breaks click-outside-to-close.

`GlobalFocusGrab` is only meaningful for a surface a click can land beside.
The modal capture surfaces cover the whole screen and dismiss themselves from their own input, so their absence from the grab is correct rather than missing.
The region selector and screen translator close on `Escape`.
The snap preview and the first-run workspace hint are absent for the same reason read the other way: the preview accepts no input at all, and the hint is masked to its own rectangle, so a click beside either lands on whatever is underneath and neither has anything to dismiss.

A surface that is fullscreen but masked to a smaller item, like the cheatsheet, is the case that does need the grab: outside the mask the click reaches the window beneath, and the grab is the only thing that notices.

Every layer surface asks for the keyboard only while its own flag is open, as `flag ? OnDemand : None`; `tests/test_keyboard_focus_gated.sh` fails a bare `OnDemand` or `Exclusive`.
The few windows that exist only while shown (modal dialogs, capture overlays, the session menu, the screensaver, the polkit prompt) are named in that test with the reason.

Inside a surface that has the keys, the shared controls answer them one way.
The focused control wears a 2 px ring in the text colour of the surface it sits on: its window's scheme on the bar's glass, the island and the right panel, the theme's text colour elsewhere; never the accent, only while its window has the keys, and never for a click (`modules/common/widgets/FocusRing.qml`, in every RippleButton, GroupButton, rail button, Styled control, MaterialTextField and MaterialTextArea).
A part that marks focus its own way turns it off: the session menu's raised tile.
`Enter` and keypad `Enter` press a focused button as `Space` does, and the key stops at the button, so the surface around it (a notification group, the wallpaper grid, the assistant) does not act on it as well; with the focus on the surface itself, its own `Enter` stands (`PressOnEnter.qml`).
`Tab` and `Shift+Tab` leave a MaterialTextArea; no value in it is meant to hold a tab.
`Enter` in one ends the edit, as in a text field, and types no newline; a value of several lines says `multiline` and keeps it, and the system prompt is the only one.
A ConfigSwitch is one stop: the row wears the ring and answers `Enter` and `Space`, and the switch in it only shows its state.
A row of choices (ConfigSelectionArray: the bar's position, the time format, the Super key's symbol) is one stop, as a group of radio buttons is: `Tab` lands on the selected choice, `Left` and `Right` move along the row and select as they go, and once the row wraps `Up` and `Down` go to the nearest choice on the line above or below; at the row's end the key goes on to the page.
A text value (MaterialTextField, MaterialTextArea) wears one mark: given the keys, the ring alone, in place of its outline or underline; clicked into, no ring, the outline keeps its resting colour and the caret, in the text colour, shows where typing goes; neither ever wears the accent.
A drop-down list lights the row the keys are on as the pointer lights a row, and a slider moves by its own step (the night light's colour temperature by 100 K, gamma by one point).
`tests/test_keyboard_foundation.sh` drives all of this with real keys, `tests/test_keyboard_settings.sh` the values and switch rows of Settings, `tests/test_keyboard_settings_choices.sh` its rows of choices, text values, list, sliders and Page keys, and `tests/test_keyboard_welcome.sh` the first-run window's locale value.

Settings opens with the keys on the current page in its list, which is one stop: `Up`, `Down`, `Home` and `End` show each page, and `Enter`, `Space` or `Right` go into the page's first control.
`Tab` walks the page in reading order and comes round by the title bar's rail toggle and Close to the list; `Shift+Tab` is the same loop backwards.
`Escape` in a value being typed goes back to the list and closes Settings anywhere else; `Ctrl+PageDown`, `Ctrl+PageUp` and `Ctrl+Tab` turn the pages from anywhere, and `PageDown` and `PageUp` alone scroll the page shown, so a page of words with no control among them (Shortcuts, About) reads by key.
A control that goes with the keys on it (a row removed, a confirmation answered) hands them to the control now in its place, and a remove asked by key puts them on Cancel first (`modules/settings/SettingsKeys.qml`).
A link in a page's words (About's) is a stop with the ring and opens on `Enter` or `Space`, as a click does; the Shortcuts search field wears the ring as every other stop does.
`tests/test_keyboard_settings.sh` drives this with real keys.

The right panel pinned with its pin button is docked, not a popup.
It leaves the grab, so a click outside does not close it; `Escape` inside it closes nothing and unpins nothing; and it asks for no keyboard (`None`) until it is clicked, which gives it `OnDemand` until it is unpinned or closed.
Only its toggle (`Super+N`) or the pin button closes it.
`tests/test_pinned_panel_focus.sh` drives it in nested Hyprland: pinned, after `Escape`, after a click outside, after a click inside, and unpinned again.
A warm `LazySurface` window is built but not mapped, because a layer window that is not visible has no surface, so it does not count.

## The bar, the list's actions and the overview by keyboard

Everything a click on the bar does, a key does too, through one entry: `Super+Alt+B` (`keybinds_bar.lua`, the `barFocus` global).
It gives the focused monitor's bar the keys and puts them on the app's first menu title, which is Window for an app that exports none, else on the logo.
Inside, the keys are the conventions and nothing new: `Left` and `Right` (and `Tab`, `Shift+Tab`, `Home`, `End`) walk the items in the order they are drawn; `Enter` or `Space` does what a click does; `Down` opens what hangs from an item; `Escape`, or `Super+Alt+B` again, gives the keys back to the window that had them.
The item with the keys wears the shared ring in the bar's text colour (`BarKeyRing.qml` on `FocusRing`); the bar does not move real focus between its buttons, because a button's own click marks its focus as the mouse's and would hide the ring.

| Item | `Enter` or `Space` | `Down` |
| --- | --- | --- |
| the logo | the apps column | the apps column |
| the app's name | its App menu, first entry chosen | the same |
| a menu title (File, Edit, Window), and `…` when they overflow | that menu, first entry chosen | the same |
| what is playing | the island on its page | |
| a desk | go there | the overview |
| the first-run desk hint | dismiss it | |
| the pomodoro | the island on the timer | |
| a pinned tray icon | what its click does: the app, or its menu for a menu-only app | its menu |
| the tray's arrow | the list of the rest | the same |
| a mode light | what its click does: stop the recording or the dictation, unmute the mic, turn keep awake or Do Not Disturb off; mic in use opens the sound settings | |
| the update glyph | its popup, first button focused | |
| the input source | the next layout | |
| Wi-Fi, the battery, the clock | the right panel on the network list, on the battery page, or as it opens | |

A menu opened from here has the keys while it is up: `Up` and `Down` choose, `Enter` (or `Space`) takes, `Right` opens a submenu and `Left` comes out of one, `Escape` goes back one level.
The App menu, the app's own menus and Window read as one menubar: `Left` and `Right` go on to the neighbouring title, and past the last come round to the App menu.
`Escape` from a menu's top level brings the keys back to its item; taking an entry, or a click away, gives them back to the app.
In the tray's list, `Up` and `Down` choose a row, `Tab` reaches its Pin and Menu buttons, `Right` opens the app's menu beside the list, and `Enter` does what a click on the focused part does.
A tray icon's own menu is a popup of the bar with no keyboard of its own, so the bar keeps the keys and hands them to it.
A click on the empty bar closes that menu, whether a click or a key opened it.
A surface an item opens (the right panel, the island, the apps card, an update popup) takes the keys with its own grab, which ends the bar's.
There is no type-ahead anywhere in these menus.
`tests/test_keyboard_bar_search_overview.sh` drives the bar, the apps column's list and the overview with real keys typed into the KWin the nested Hyprland runs in (`tests/kwin_fake_keys.py`), because Hyprland fires no bind for wtype's virtual keyboard.
Its items part puts every item on the bar at once and presses each in turn; the two microphone lights need PipeWire, which the nested session does not run, so its mics part lights them with stand-ins for `services/Privacy.qml` and `services/Audio.qml` and presses those.

In the apps column's list, the hover is not the keys: the pointer over a row gives it a lighter plate and shows its actions to click, and `Enter` still opens the current row.
On the current row, `Right` (from the end of what you typed) or `Tab` reaches its first action, `Right` and `Tab` go on, `Left` and `Shift+Tab` go back and past the first come back to the field, `Up`, `Down` and `Escape` come back too (`Up` and `Down` moving the current row), and a letter goes back to the field and is typed; `Enter` presses the focused action, which wears the ring in the column's text colour.
The chips themselves say that a row has actions; there is no line of key hints.

In the overview the keys go over the windows themselves, and over a desk only when it has none.
It opens on the focused window, ringed in the theme's text colour; the arrows move to the window or empty desk in that direction, nearest edge first, and to another desk only when that desk lies that way (`Down` from a desk on the top row goes to the row under it, not to a window beside it), and `Tab` and `Shift+Tab` go in reading order; `Enter` focuses the window or goes to the desk; `Delete` closes the window and the keys go on to the next; Alt with an arrow moves the window to the desk beside its own (above or below in the grid), Alt with a digit to that desk, `0` being 10, and the keys stay on it.
These are the overview's own keys, not a submap: none of them is a compositor chord (no bare Alt with an arrow or a digit is bound), so they reach it while it holds the keyboard, every global chord keeps working with it open, and a shell that dies with it open strands no keyboard in a submap.
`Super+Alt` with a digit stays the chord that moves the focused window from anywhere.

## App icons

Every app icon the shell draws goes through `AppIconPlate` (`modules/common/widgets`): the apps column's grid and list, the dock, the Overview, the bar's workspace and active-window icons, and the region selector's window targets.
`tests/test_icon_plate_sites.sh` lists those sites and fails on one that draws an icon around the plate.

The plate is a squircle whose corner is 28 % of its side and follows `rounding_power` (2.5), filled with the highest surface layer in dark mode and white in light, with a 1 px edge and an elevation-1 shadow.
An icon sits at 72 % of the plate.
When the active icon theme draws the icon itself and declares a full-bleed body (`app-icon-plate.js` lists the themes, WhiteSur-green at 6.25 % to 93.75 % of the canvas), the icon is cut to the squircle instead, so its body fills the plate and any overhang is clipped.
The theme comes from `QS_ICON_THEME`, else `[Icons] Theme` in `kdeglobals`, and a theme with no entry is never masked.
`bare: true` drops the plate and draws the icon alone at full size, never masked; the bar uses it (the workspace strip and the launch icon beside the title), since a pill already is the tile there and a white plate on the glass reads as a sticker.
Where the active theme draws an app as a full-bleed tile of its own (koompi-icons gives Chrome a white squircle), a bare icon is the one the app ships instead: `scripts/colors/app_own_icons.sh` indexes hicolor, then pixmaps, then the themes the active one inherits (breeze), and `AppIconBodies.ownPath` hands it out. An app that ships no icon of its own keeps the theme's.
Some apps ship a logo on a flat light tile themselves (Antigravity's white squircle, a web app's white disc); for an app with a desktop entry, `scripts/colors/light_tile.sh` cuts the logo out of it with ImageMagick, cached in `~/.cache/koompi/bare-icons` per source file and pruned when no app asks for it. A dark tile keeps its ground, since its logo was drawn for the dark, and so does a logo that is mostly near-black, which would vanish on the dark bar.
An icon that resolves to nothing (including `image-missing`) shows the first letter of the app's name on the plate.

The plate's shadow and each masked icon are drawn once into a texture (`AppIconPlates`, keyed by size, colours and icon) and every plate reuses it, so nothing runs a shader per plate per frame.
`tests/test_icon_plate_render.sh` counts the renders: sixteen animated plates cost one plate texture and one mask per distinct icon, and a second grid of the same icons costs none.
Sizes snap up to 16, 24, 32, 48, 64, 96, 128, 192 or 256 for the texture and are scaled to the size asked for.

## Motion

One budget for every surface, from decision D6 of the 2026-10-07 audit: a panel or popup arrives in 200 ms and leaves in 150, a small move takes 120, the workspace slide takes 300, and nothing overshoots.
The shell's half is the `animation` roles and the duration ladder in `modules/common/Appearance.qml`, and Hyprland's half is the leaves in `hyprland/general.lua`.
`tests/test_motion.sh` and `tests/test_motion_hypr.sh` hold both, so a surface that picks a role instead of a number is on the budget without a decision.

The apps column is a layer Hyprland does not animate, so its motion is the shell's alone.
The right panel arrives and leaves through the shell's own move (below), and its drawer pages and its height through the shell's.

A panel that hangs from the bar comes out from beneath it, never across it.
The founder asked for it on 2026-10-11, for a smoother drop: a card that slides down from the screen edge passes over the bar on its way, and the eye reads that as two things colliding.
So such a panel's window starts at the bar's lower edge and clips its content, the card moves inside it with the enter and exit roles from a `reveal` property, the window stays visible until `reveal` reaches 0, and Hyprland does not animate the layer (`no_anim`).
The island does this, coming down out of the bar (with `island.tab` on, growing down out of its tab); the apps card and the right panel come in from the screen's left and right edges instead, their tops on the bar's edge every frame, so they do not cross the bar either. The island's size follows its page with `elementResize`, and a page's content swaps with `elementMoveFast`. Anything else under the bar, such as the wallpaper selector, appears in place (Hyprland's popin). `tests/test_right_panel_flush.sh` fails on any `slide top` layer rule and reads the right panel's slide and its height frame by frame.
A bar popup is not animated by Hyprland (`no_anim` on `quickshell:barMenu`): its glass comes at once, so nothing under the blur's 0.2 floor shows, the card grows from 97.5 % and its rows fade in on `elementMoveFast`, and under Reduce Motion the fade alone.

`appearance.reduceMotion` (Settings, Quick, off by default) stops every spatial move in the shell, leaves fades at 100 ms, and turns Hyprland's animations off.
Hyprland's half goes through `services/HyprlandModes.qml`, which also owns Game mode's hold on the same option, so neither can undo the other.
With Reduce Motion on, every step of the ladder but `snap` is 0.
A step is therefore never a timer interval, so a Timer that needs a number writes it (`tests/test_motion.sh` fails on one that borrows a step).
A loop whose duration can reach 0 stops under Reduce Motion, as `ThinkingIndicator` and the lock screen's fingerprint pulse do: `tests/test_motion.sh` reads every `loops: Animation.Infinite` in the shell and fails on one that borrows a step or a spatial role without a `running` that checks `reduceMotion`.

## The tour is a utility surface, not a role

`20260804-guided-tour` adds a guided walkthrough of the whole desktop, and it joins **no** role.
The rule below says a new capability joins an existing role or this document changes first, so the exception is worth stating rather than leaving to be rediscovered: the Roles table describes the four surfaces that may claim a primary gesture or a bare `Super` chord, and the model already carries utility surfaces outside it - the cheatsheet, the session menu, the wallpaper selector.
The tour joins that category. The Roles table stays at four.

Its entry point is `SUPER + SHIFT + Slash`, beside the cheatsheet on purpose: the tour is what a new user needs before the cheatsheet means anything, and the cheatsheet is what they reach for afterwards.

It registers **persistent** rather than dismissable, which is the one place it departs from every other non-bar surface.
Each of its steps opens the real surface it is describing, and nearly all of those are dismissable; a dismissable tour would be closed by the shared grab the moment it demonstrated anything.
That is the same reason the bar and the on-screen keyboard are persistent.

KOOMPI is keyboard first, so the tour teaches the tiling moves before the mouse: focus with `Super+arrows`, move with `Super+Shift+arrows`, send to a desk with `Super+Alt+number`, `Alt+Tab` back to the last window.
The cheatsheet puts the Window group in the first column and lists those rows first, in that order (`FIRST` in `cheatsheet-binds.js`, not the order of `keybinds.lua`).

## Workspaces

The bar shows the workspaces in use: the occupied desks out of the ten there are, the active desk if it is empty, and one empty "new desk" slot (the lowest free number), from one shared rule in `modules/common/functions/workspace-slots.js`.
Desk numbers are fixed. Nothing is renumbered, created or destroyed by the bar, so `Super+<number>` always reaches that desk, and a gap stays a gap: desks 1, 2 and 5 in use draw 1, 2, 5 and an empty 3.
`Super+<number>`, `Super+Alt+<number>` (the desk gets a window) and the 4-finger swipe onto an empty desk make that desk appear in the bar; it leaves again once it is empty and you are elsewhere.
Walking desks has ends. The swipe, `Ctrl+Super+Left/Right`, `Super+PageUp/PageDown`, the wheel over the bar and the send-one-over keys step through the desks that exist on that screen in number order, then one empty desk past the last, and stop; left stops at the first, and nothing wraps. The keys and the wheel run `desk_walk` in `hypr/hyprland/lib/init.lua`, the swipe gets the same rule from `workspace_swipe_use_r = false`. There are ten desks (`MAX_DESKS`): the walk stops at 10, and a guard in the same file brings anything that lands past 10 (a swipe off the end, a script, a restored session, a typed dispatch) back to desk 10, leaving alone the ids near the top of the range where the lock screen parks each monitor.
A desk with a window shows the icon of its biggest window, an empty one its number; holding Super, or `bar.workspaces.alwaysShowNumbers`, shows every number (`face()` in the same file). With `bar.workspaces.showAppIcons` off, or an icon that does not resolve, the number is drawn instead; the fixed row keeps a dot for an empty desk.
Slots fade and resize with the `elementMove` role, which Reduce Motion cuts to instant.
`bar.workspaces.dynamic: false` (Settings, Bar, "Show only the workspaces in use") brings back the fixed row of `bar.workspaces.shown`.

## Rules for adding to this model

A new capability joins an existing role.
If it does not fit one, the model is wrong and this document changes first.

A new bind carries a `description` prefixed with its group, or it will not appear in the cheatsheet.
Binds in a group that share a description are one cheatsheet row listing every chord, simplest first, so a second chord for an action reuses its description word for word.
A description says what happens and never names its keys, because the sheet prints the keys beside it.
The AI key sends Super and Shift itself and Hyprland sees `SUPER + SHIFT + code:201`, so the sheet prints that chord as `AI`, and `Alt + AI` with Alt; no other key drops its modifiers.
A run of numbered or directional binds (`Workspace: Focus 1` to `10`, `Window: Focus Left` to `Down`) becomes one row only when each key is the number or direction its own description names.
The sheet keeps every row inside its column: a long description wraps and a wide chord wraps, and the page scrolls, with no scrollbar, when the rows outgrow the panel.
On a screen under about 1420x890 the panel stops short of the screen edges and the bar: the Keybinds page scrolls as before and the Elements page makes its tiles smaller (down to 66x56 at 1366x768) so the whole table stays in view.

A new panel registers with `GlobalFocusGrab` and gates `WlrLayershell.keyboardFocus` on its own open flag, both, not one.
Its window is built through `LazySurface`, so it does not exist while it is closed.

A surface gets exactly one keyboard entry point.
Extra ways in belong to pointer and gesture, and each of those needs a reason to exist beyond being possible.
