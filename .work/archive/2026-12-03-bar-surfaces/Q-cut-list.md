# Q: the cut list (decisions 2, 3 and 4)

Read-only audit of `koompi-desktop` on `dev` at `c90df07c5`, with the founder's nine uncommitted files as they stand in the main checkout. Nothing was run, nothing in the repo or under `~/.config` was changed, and no screenshots were made. The founder's live config (`~/.config/koompi/config.json`) was read for bar, module and appearance keys only; no secrets were printed.

How to read it:

- "verified" means read in the code at the cited `file:line`; "unverified" means I did not see it in code or it needs a running shell.
- Paths are under `dots/.config/quickshell/koompi/modules/` unless they start with `hypr/` (under `dots/.config/`), `services/`, `scripts/`, `tests/`, `docs/` or `~`.
- **M** = the cut breaks an existing user's setup unless a migration under `docs/agents/migrations.md` repairs it. **C** = no breakage, but a value an existing user chose is replaced without asking; the founder's own config is named where it differs. A default change alone does not reach a user who changed the value: `koompi update` merges config defaults three ways and the user's value wins (`sdata/install/update.sh:190-229`). So "decide for the user" means the code stops reading the key, and the stored value goes inert.
- Rows in each table run from the highest-value, lowest-risk cut down.

## Summary

The desktop has **25 duplicate doors** (table A): places where one thing is done or seen in two or more ways. The worst are three bar buttons side by side that open the same panel, battery detail in five places, night light in four, seven settings that Settings itself shows twice, and a whole second shell (waffle, 141 files, 11,479 lines) one accidental chord away. The default horizontal bar can show **28 items** (table B). I would keep 20, cut 8, and fold the hover popups into the island and the panel. At rest on a laptop with nothing playing, that takes the bar from about 13 visible items to about 9. Settings has **225 user-facing options across 18 pages today** (table C); I would keep **30**, and add 3 on Input that people need and cannot set today. Config defaults hold **333 keys**: 141 have no Settings control and 8 are read by nothing at all. On wallpaper colour (table D): the founder's purple is `appearance.palette.type: "scheme-fruit-salad"` with an empty accent. It is frozen from an old wallpaper, because per-desk wallpapers never re-theme. A fresh install loses the KOOMPI green on its first login, because picking any wallpaper clears the accent and the first run picks one. A fixed palette seeded from `#00A859` replaces it. That needs one migration to regenerate existing users' colours. **Four cuts need a migration or a founder decision first**: waffle (**M**), the fixed palette (**M**), the widget overlay's notes file (**M**-lite), and the island tab, which the founder asked for on 2026-12-03.

Screenshots referred to below (existing, not new):

- `/home/userx/.tmp/H-handoff/pages/dark-window-under.png`: the bar's right end (`us`, Wi-Fi, sliders, bell, clock), the island's Day page with its "Weather is off" and "This week" tiles, and the desktop clock on the wallpaper.
- `/home/userx/.tmp/K-handoff/final/en-dark-1366/en-dark-1366.png`: Settings, Displays, with its own Night light block; the island tab under the bar.
- `/home/userx/.tmp/N-handoff/shots/crops/dark-bright-tab-c.png`: the half-star tab and the desktop clock.
- `/home/userx/.tmp/N-handoff/shots/crops/dark-bright-day-c.png`: Day page; "This week" repeats the month beside it.
- `/home/userx/.tmp/H-handoff/pages/dark-plain-main.png`: the right panel.

## A. Duplicate doors (decision 2)

| # | One thing, several doors | Where each copy lives | Keep | Cut, and what it touches | Risk |
| --- | --- | --- | --- | --- | --- |
| A1 | **The right panel has three bar buttons side by side**, plus `Super+N` and a hot corner | sliders glyph `koompi/bar/BarContent.qml:321-338`; bell `koompi/bar/NotificationButton.qml:13-15` (placed `BarContent.qml:340`); clock `BarContent.qml:342-362`; vertical bar: clock `koompi/verticalBar/VerticalBarContent.qml:139`, bell `:152`, sliders `:233` | **The clock**, carrying the unread dot (it did before `4fa337f82`, 2026-10-22). Alternative: the bell. | Sliders glyph and bell go; `NotificationUnreadCount` moves onto the clock. Touches `tests/test_bar_wiring.sh:3-37,94-107` (asserts the bell and the glyph), `docs/navigation.md:86,110-116`, manual 05. | Low. **C**: the founder shows a count on the bell (`showUnreadCount: true`) |
| A2 | **Date and to-dos: clock hover popup vs the island's Day page** | `koompi/bar/ClockWidgetPopup.qml:12-71` (hover, and `Super+Ctrl+3` via `hypr/hyprland/keybinds_shell_extra.lua:31`); Day page `koompi/island/pages/DayPage.qml` (`Super+Alt+D`) | Island Day | The popup goes; bar popups renumber 1..2. The horizontal bar draws no date (`BarContent.qml:357` `showDate: false`), so the popup is the bar's only date: **put the date on the clock** ("Fri 5 Dec 14:32"). Touches `tests/test_bar_keys.sh`, `tests/test_popup_clamp.sh`, `navigation.md:95`. Note: `navigation.md:45` says the clock shows the date; the code does not. | Low |
| A3a | **Settings shows battery thresholds twice** | General `settings/GeneralConfig.qml:63-125`; Power `settings/PowerConfig.qml:141-185` (same `battery.*` keys) | Neither as an option (C: decide) | The General copy goes; see C for the values | Low |
| A3b | **Volume protection twice** | General `GeneralConfig.qml:21-55`; Sound `settings/SoundConfig.qml:159-195` | Neither as an option (C) | The General copy goes | Low |
| A3c | **Bar position and bar style twice** | Quick `settings/QuickConfig.qml:298,331`; Bar `settings/BarConfig.qml:32,93` | Neither (C, A21) | Both go | Low |
| A3d | **AI on/off twice, and they disagree** | General `GeneralConfig.qml:207-209` (No / Yes / Local only); Privacy `settings/PrivacyConfig.qml:82-84`, a switch that writes `1` or `0`: turning it off and on turns "Local only" into "Yes" | **Privacy**, made three-way | The General copy goes | Low |
| A3e | **The system prompt editor twice** | AI `settings/AiConfig.qml:325`; Services `settings/ServicesConfig.qml:16` | Neither (C: file only) | Both go | Low |
| A3f | **Weather switched on from the Bar page, for a bar with no weather** | `BarConfig.qml:179` writes `bar.weather.enable`, which only gates the island's weather tile (`koompi/island/pages/day/DayTiles.qml:50`); the tile has its own Turn on with the privacy line (`DayTiles.qml:55-62`) | The tile's Turn on | The Bar page switch goes | Low |
| A3g | **Two switches hide the desktop clock** | Enable `settings/BackgroundConfig.qml:77`; "Show only when locked" `:115` hides it from the desktop and nothing else, because the lock draws its own clock (`koompi/background/widgets/clock/ClockWidget.qml:18-22`) | Neither (A9 cuts the desktop clock) | Both go | Low |
| A4 | **Battery detail in five places** | bar hover popup `koompi/bar/BatteryPopup.qml` (time left, health, cycles; `BatteryIndicator.qml:26,51`; `Super+Ctrl+2`); panel row `koompi/controlCenter/CcMainPage.qml:327` and page `CcBatteryPage.qml`; Settings Power `PowerConfig.qml:12-60`; island tile `koompi/island/pages/day/BatteryTile.qml` | Bar glyph and percent; a click opens the panel's Battery page; Settings Power | Hover popup and island battery tile go. Time left and health move onto `CcBatteryPage`. Touches `test_bar_keys.sh`, popup numbering. | Low |
| A5 | **Night light in four places** | panel tile `CcMainPage.qml:259`; panel Display page `controlCenter/CcDisplayPage.qml:15-54` (on, Automatic, warmth, gamma; opened by the brightness row's chevron `CcMainPage.qml:304`); Settings `settings/DisplaysConfig.qml:318-350` (the same four); bar mode light `koompi/bar/ModeIndicators.qml:149` | Tile = the switch; Settings = schedule and warmth | Panel Display page, the Settings on/off, gamma in both places, and the bar light (B13) go. Touches `tests/test_control_center.sh` (Display page). | Low |
| A6 | **An AI door that bypasses the assistant** | `Super+Shift+Alt+right-click` "Generate AI summary for selected text" (`hypr/hyprland/keybinds.lua:161`), which calls ollama directly (`hypr/hyprland/scripts/ai/primary-buffer-query.sh:13-27`), not the assistant's model routing | The window (`Super+A`, the star) and the island's Ask (`Super+O`) | The bind and `scripts/ai/` (3 files) go | Low |
| A7 | **Duplicate chords** (stock `keybinds.lua`, regenerated into the cheatsheet) | `Super+Alt+R` = `Super+Shift+R`, record region (`keybinds.lua:129,132`); `Ctrl+Alt+T` = `Super+Return` (`:420,:419`); `Super+Alt+W` = `Ctrl+Super+Alt+T`, random wallpaper (`keybinds_shell_extra.lua:45`, `keybinds.lua:93`); desk left/right on 7 chord families: `Ctrl+Super+arrows`, `Super+PgUp/PgDn`, `Ctrl+Super+PgUp/PgDn`, `Super+wheel`, `Ctrl+Super+wheel`, `Ctrl+Super+[ ]`, `Ctrl+Super+Up/Down` (jump 5) (`keybinds.lua:330-375`); two task managers, `Ctrl+Shift+Esc` (`:428`, gnome-system-monitor or btop window) and `Super+\` (`:56`, btop scratchpad) | The first of each; `Ctrl+Super+arrows`, `Super+wheel` and the swipe for desks; `Ctrl+Shift+Esc` | The rest go. Users' `custom/keybinds.lua` is untouched. Touches `tests/test_cheatsheet_binds.sh` and the manual's tables. | Low (habit) |
| A8 | **Keep awake, power profile, charge limit: panel and Settings** | Keep awake: tile `CcMainPage.qml:249`, Settings `PowerConfig.qml:188-195`, bar light. Power profile: tile and list `CcMainPage.qml:212`, `CcPowerPage.qml`; Settings `PowerConfig.qml:88-125`. Charge limit: `CcBatteryPage.qml:49`, `PowerConfig.qml:62-70` | Keep awake and power profile in the panel (they are modes); charge limit in Settings (a setting) | The Settings copies of the two modes go; the panel's charge-limit row becomes a line of text | Low |
| A9 | **A second clock on the wallpaper**, on by default (`common/Config.qml:281`), plus a desktop weather widget (off) | `koompi/background/widgets/clock/` (18 files, 1,158 lines), `widgets/weather/` (61 lines); the bar clock; the lock clock | Bar clock; the lock clock, which reuses the clock components (`koompi/lock/LockClock.qml:7,43,60`) | Desktop clock and weather widgets go: 29 Settings options and about 30 config keys, plus Gemini wallpaper "AI styling" (`scripts/colors/switchwall.sh:227-229`). Shown in `N-handoff/.../dark-bright-tab-c.png`. | Low. **C**: the founder customised 9 cookie keys, but his desktop clock is already hidden (`showOnlyWhenLocked: true`) |
| A10 | **Lyrics online: Privacy and the island** | `PrivacyConfig.qml:97-101`; the island's "Always look up" (`navigation.md:68`) | Privacy switch; the island keeps its one-shot "Look up online" | "Always look up" goes | Low |
| A11 | **Translate typed text in two places** | the island's Ask → `Tab` → Translate (`navigation.md:73`); Search `translate <text>` (`services/launcherSearch/Translator.qml:19-36`), the same `trans -brief` call | The island's Translate; the screen translator (`Super+Shift+T`) is a different job and stays | Search's translate row goes | Low |
| A12 | **Model choice in four places that disagree** | Settings AI "On this machine / Remote" (`AiConfig.qml:23-36`; it shows "Remote" while Automatic is on, because anything but `local` maps to `remote`); chat picker `koompi/aiChat/composer/ModelPicker.qml:22`; `/model` (`aiChat/ChatCommands.qml:14`); "Use ChatGPT when online" (`settings/ai/ChatGptProvider.qml:303`) | The chat's picker, with Automatic; the ChatGPT switch as the privacy choice | The Settings selector and its 5 model and endpoint fields go to file-only | Low |
| A13 | **The dock: a third app launcher**, off by default and off for the founder | `koompi/dock/` (5 files, 544 lines); Settings `settings/interface/DockSection.qml:11-39`; `panelFamilies/KoompiFamily.qml` loader | Search, Launchpad and the bar's desk icons | The dock goes, with 4 options and 8 keys | Low. **C** for anyone with `dock.enable: true` |
| A14 | **The hot corner: a fourth door to the right panel**; the top-left corner's wheel is a third brightness control | `koompi/screenCorners/ScreenCorners.qml` (201 lines); `settings/interface/SidebarsSection.qml:28-132` (9 options) | The clock and `Super+N` | Corners go, except the fake screen rounding, which shares the window (`navigation.md:170-171`) | Low to medium (habit) |
| A15 | **The wheel over the bar's halves**: brightness on the left, volume on the right, each with a hover glyph | `BarContent.qml:114-140` and `:246-273` (`ScrollHint`) | The keys and the panel sliders | Both wheels and hints go; the strips become inert, as they already are for clicks | Medium (documented in manual 05) |
| A16 | **Learning the keys in four places** | cheatsheet `Super+/`; Settings Shortcuts page `settings/ShortcutsConfig.qml` (read-only, its own key renderer); tour `Super+Shift+/` (`keybinds.lua:65`); welcome window `Shift+Super+Alt+/` (`keybinds.lua:74`, `welcome.qml:147` hosts `FirstRunGuide`); first-run toast "Hit Super+/" (`services/FirstRunExperience.qml:12-13`) | Cheatsheet and tour | The Shortcuts page item opens the cheatsheet; the welcome window goes and the first run starts the tour | Low to medium |
| A17 | **Wallpaper in seven doors** | Quick page buttons (`QuickConfig.qml:106,120,134,148`: KOOMPI library, Cambodia, Abstract, choose file); the selector `Ctrl+Super+T`; 4 random chords (`keybinds.lua:93`, `keybinds_shell_extra.lua:45-49`); Background page; Services Pixabay key (`ServicesConfig.qml:72-104`) | The selector, with its three sources as tabs, and one random chord | The Quick buttons become one "Choose wallpaper"; the extra chords and the Pixabay key go (Cambodia art falls back to Wikimedia without a key, per `ServicesConfig.qml` help text) | Low |
| A18 | **The keyboard language shown twice on the bar** | layout text `koompi/bar/HyprlandXkbIndicator.qml:16-17,47` (shown with more than one xkb layout; `hypr/hyprland/general.lua:224` has `us,kh`); Fcitx's tray icon, pinned by default (`Config.qml:630`) | One: whichever actually types Khmer (xkb `kh` or fcitx5; **unverified**) | The other goes | Low |
| A19 | **Extra doors into Overview and Launchpad** | Overview: `Super+Tab`, 4-finger up, right-click on the desks (`BarContent.qml:190-200`). Launchpad: 4-finger spread only (`hypr/hyprland/general.lua:46-53`) | The three roles (find, browse, windows) stay as `navigation.md` defines them | The desks' right-click goes. **Gap, not a cut**: without a touchpad nothing opens Launchpad. | Low |
| A20 | **The widget overlay (`Super+G`)**: a gaming overlay from upstream | `koompi/overlay/` (19 files, 1,991 lines): crosshair (Valorant code), FPS limiter, a floating GIF from tenor.com (`Config.qml:577`), recorder (a copy of `Super+Shift+R`), resources (a copy of `Super+\`), notes (a second notes store, `common/Directories.qml:42`), volume mixer (a copy of `Ctrl+Super+V` pavucontrol and the panel's Sound list) | pavucontrol for per-app volume; the island's to-do for notes | The overlay goes: 4 options, 6 keys, `keybinds.lua:68`, loaders in both families. The notes file (`~/.local/state/quickshell/user/notes.txt`; the founder's is 85 bytes from Sep 14) must stay on disk or be appended to the to-do list. | Medium. **M**-lite (user notes) |
| A21 | **A second bar layout** (left or right) and a bottom position | `koompi/verticalBar/` (7 files, 798 lines), with its own media popup (`VerticalMedia.qml`, a second media surface beside the island) and resource meters; it has no window identity, app menus, update badge or attached island. Chosen at `QuickConfig.qml:298`, `BarConfig.qml:32` | The top horizontal bar | The vertical bar, `bar.vertical` and `bar.bottom` go; `bar/Resources.qml` and `bar/Resource.qml` are already used by nothing | Medium. **C** for anyone not on top (the founder is on top) |
| A22 | **Two lock screens** | the Quickshell lock; Hyprlock behind `lock.useHyprlock` (`settings/interface/LockScreenSection.qml:45`, `common/panels/lock/LockScreen.qml:143`) | The Quickshell lock | The Hyprlock path in the shell goes. **Unverified**: whether hypridle or a crash path still needs Hyprlock as a fallback; check before cutting. | Medium |
| A23 | **The right panel's subpages repeat Settings** | Display page (A5); Battery page charge limit (A8); Edit page (7 optional tiles, `controlCenter/CcEditPage.qml`, `controlCenter.extraModules`) | Battery page (status); a fixed tile set | Display page goes (A5); Edit page goes (C) | Low. **C**: the founder shows all 7 optional tiles |
| A24 | **Sound mute on the tile and the slider** | Sound tile disc mutes (`CcMainPage.qml:197-206`); the Volume slider's icon shows mute (`:309`) | The tile | Already noted in `docs/design/sidebars-2026-12.md` §6; cosmetic | Low |
| A25 | **Two shell families**: koompi and waffle (a Windows look-alike with its own bar, start menu, action center, notification center, task view, lock, OSD, session screen, polkit, snip) | `panelFamilies/WaffleFamily.qml`; `modules/waffle/` (141 files, 11,479 lines); switched by `Ctrl+Super+P` (`keybinds.lua:103`), the `panelFamilyCycle` shortcut and `panelFamily` IPC (`shell.qml:43-79`); no Settings entry; manual 05 tells users about it | koompi | waffle and the chord go, with `waffles.*` (7 keys) and `calendar.locale` (read only by waffle). **The founder has uncommitted WIP in `waffle/taskView/TaskViewContent.qml`** (the desk cap at 10), so wait for that commit. | Medium. **M**: with `panelFamily: "waffle"` stored, `shell.qml:53` loads no family at all. A migration resets it to `"ii"` (or the loader ignores the key). The founder is on `"ii"`. |

Not counted as duplicates, on purpose: Search commands, which index other doors (a sanctioned role); `Print` and `Super+Shift+S` (a hardware key beside a chord); the session doors (`Ctrl+Alt+Delete`, the panel's power button `koompi/sidebarRight/SidebarRightContent.qml:219-223`, `Super+L`); the island's own doors (decision 1 belongs to other workers; see B6 to B8).

## B. Bar icons (decision 3)

The default config and the founder's live config load the same horizontal top bar (`bar.vertical: false`, `bar.bottom: false` in both). "Clear" means the meaning reads without its tooltip.

| # | Item, left to right | Shows | A click does | Clear? | Island or panel already covers it? | Default / founder | Verdict |
| --- | --- | --- | --- | --- | --- | --- | --- |
| B1 | **KOOMPI star** `koompi/bar/AssistantButton.qml` | the logo; a dot when an answer lands unread (`:44-55`) | opens and closes the assistant window, on press, not click (`:40-41`) | No: a logo, no tooltip | No | shown / shown | **Keep: the one button.** Founder decides what it opens (assistant as now, my default; or an Apple-style KOOMPI menu). Fix: it vanishes when `policies.ai` is 0 (`:19-20`), which leaves the bar with no logo. |
| B2 | App identity: icon, name, title, "Opening…" (`koompi/bar/ActiveWindow.qml`) | the focused app | window actions menu (`windows.actionsMenu`) | Yes (text); that it is clickable, no | No | shown / shown | Keep |
| B3 | App menus: File, Edit, View (`ActiveWindow.qml:215`, `GlobalMenu.qml`) | the app's menus | opens them | Yes | No | shown / shown | Keep |
| B4 | Desks strip (`koompi/bar/Workspaces.qml`, founder WIP) | desks in use, icons or numbers | goes to the desk; right-click opens Overview; the wheel steps desks | Yes, except right-click | Overview | shown / shown (Han numerals) | Keep; cut the right-click (A19) |
| B5 | Desk hint (`koompi/bar/WorkspaceHelp.qml`) | once, on a first run | Got it | Yes | No | first run only | Keep |
| B6 | Media chip (`koompi/bar/Media.qml`, in `IslandChip`) | ring and glyph while playing | hover or left-click opens the island; middle plays or pauses; right or forward skips; back goes back (`Media.qml:72-86`) | Mostly; hidden buttons, no | It is the island's resting face | while playing | Keep; cut the hidden right, middle and back buttons |
| B7 | Timer chip (`koompi/bar/Pomodoro.qml`) | pomodoro time while running | opens the island's Timer (`:45-50`) | Yes | Same | while running | Keep |
| B8 | **Island tab**: half a KOOMPI star under the bar's centre (`koompi/island/IslandTab.qml:30-56`) | the half-star | toggles the island; the tip is `Super+M` | No; and it is a **second star meaning something else** than B1 | The island has 8 doors (`Super+M`, `Super+O`, `Super+Alt+C/D/T`, both chips, hover) | on / on (`island.tab`) | **Cut if the one-logo rule stands.** The founder asked for this tab on 2026-12-03 (`.work/BACKLOG.md:23`), so decide it with B1. |
| B9 | Scroll hints at both ends (`BarContent.qml:133-140,266-273`) | a glyph on hover only | nothing; the wheel changes brightness or volume | No | Panel sliders, keys | hover / hover | Cut (A15) |
| B10 | Pinned tray icons (`koompi/bar/SysTray.qml`) | apps the user pinned | the app's own action or menu | Yes (their own icons) | No | Fcitx only / **every tray app** (`invertPinnedItems: true`) | Keep the pin; cut the invert switch. **C** for the founder |
| B11 | Tray button: chevron, "Background apps", attention dot (`koompi/bar/SysTrayButton.qml:21`) | that background apps exist | lists them by name with Pin | Half: a chevron | No | when any / when any | Keep |
| B12 | **Agent usage**: robot glyph and today's tokens (`koompi/bar/AgentUsageIndicator.qml:49-61`) | Claude Code, Codex and Pi token totals | hover popup; `Super+Ctrl+1` | No | No | hidden unless the file has data | **Cut from the bar**; if wanted, a section in Settings, AI. Found on the way (**unverified at runtime**): the shell reads `<StateLocation>/agent-usage.json` (`services/AgentUsage.qml:28`, `common/Directories.qml:14`), which is `~/.local/state/quickshell/` on this machine, where the founder's file is absent. The helpers write `~/.local/state/koompi/agent-usage.json` (`dots/.local/bin/koompi-agent-usage-claude:15-17`), present and current. So it is most likely hidden on every machine today, and the cut costs nothing visible. |
| B13a | Mode light: recording (`ModeIndicators.qml:111`) | red dot | stops recording | Yes | Panel tile (optional) | while on | Keep (privacy; the only stop) |
| B13b | Mode light: mic in use (`:121`) | mic | opens the panel's sound list | Yes | No | while on | Keep (privacy) |
| B13c | Mode light: mic muted (`:128`) | crossed mic | unmutes | Yes | Panel | while on | Keep (silent until a call fails) |
| B13d | Mode light: volume muted (`:135`) | crossed speaker | unmutes | Yes | Panel Sound tile; a peek on change | while on | **Cut**: silence is audible |
| B13e | Mode light: keep awake (`:142`) | cup | turns it off | Half | Panel tile | while on | Keep (invisible, drains battery) |
| B13f | Mode light: night light (`:149`) | moon | turns it off | Yes | Panel tile | while on | **Cut**: the screen itself shows it |
| B13g | Mode light: Do Not Disturb (`:156`) | circle with a bar | turns it off | Half | Panel tile | while on | Keep (toasts held silently) |
| B13h | Mode light: dictation (`:164`) | mic, red | stops and pastes | Yes | No | while on | Keep (privacy) |
| B14 | Update badge (`koompi/bar/UpdateBadge.qml:44-57`) | `system_update` glyph while updates wait | popup: Update now, Check again; middle-click rechecks | No | No | while pending | Keep; cut the middle-click |
| B15 | Keyboard layout text (`HyprlandXkbIndicator.qml`) | EN / KM | next layout | Yes | No | shown (`us,kh`) | Keep one of this and the Fcitx icon (A18) |
| B16 | Wi-Fi (`koompi/bar/NetworkIndicator.qml:29`) | connection glyph | opens the panel with the network list | Yes | Panel Wi-Fi tile | shown | Keep (state you check at a glance) |
| B17 | Battery glyph and percent (`koompi/bar/BatteryIndicator.qml`) | charge | opens the panel's Battery page; hover shows a popup (`:26-52`) | Yes | Panel Battery page | laptops / laptops (with click-to-show on, a click opens the popup instead, `:29`) | Keep the glyph; fold the popup into the panel (A4) |
| B18 | **Sliders glyph** (`BarContent.qml:321-338`) | `tune` | opens the right panel | No | It *is* the panel's third door | shown / shown | **Cut** (A1) |
| B19 | **Bell** (`koompi/bar/NotificationButton.qml`) | bell; unread dot or count | opens the right panel | Yes | Same panel | shown / shown, with count | **Fold into the clock** (A1); or keep the bell and make the clock plain text |
| B20 | Clock (`BarContent.qml:342-362`) | time only; no date (`:357`) | opens the right panel; hover popup with date and to-dos (`ClockWidgetPopup.qml`) | Yes | Island Day (to-dos), panel | shown / shown (12 h with seconds) | **Keep as the panel's one door**, with the date and the dot; fold the popup into the island (A2) |

Vertical bar only (when Bar position is Left or Right): resource meters (`koompi/verticalBar/Resources.qml`) and a media widget with its own popup (`VerticalMedia.qml`). Both go with the vertical bar (A21).

Count: 28 items, with the 8 mode lights counted one by one. Keep 20 (B1-B7, B10, B11, B13a-c, B13e, B13g, B13h, B14-B17, B20). Cut or fold 8 (B8, both B9 hints, B12, B13d, B13f, B18, B19). The hover popups for clock, battery and agent usage are not icons; they fold into the island and the panel.

## C. Options (decision 4)

Rules applied: keep an option only where people genuinely differ (scale, light or dark, language, input, accessibility, privacy) or where hardware needs it. Otherwise decide, and name the value to ship. A feature that is itself the clutter is cut.

**Totals: 225 options in Settings today, 30 after, plus 3 to add on Input. Config defaults hold 333 keys, of which 141 have no Settings control and 8 are dead.**

The 225 are the 190 controls in `settings/` (switches, number boxes, choice rows, sliders, one combo box, one scale row), 31 text fields that store a value, plus Light/Dark/Auto, the Pixabay key, the approved-commands list and the API keys. Search fields, passwords and buttons that run a one-off action are not counted.

### Quick: 7 → 2

| Option | Where | Changes | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- | --- |
| Light / Dark / Auto | `QuickConfig.qml:190-198` | theme mode | Keep | | people differ | |
| Reduce motion | `:278` | stops movement | Keep | | accessibility | |
| Colour scheme: Auto plus 8 Material names | `:223` | the wallpaper palette's flavour | Cut | fixed palette (D) | the purple comes from here | **M** (D) |
| Transparency | `:269` | panels see-through | Decide | off | the bar's glass already does this, with contrast | **C** (founder on) |
| Bar position | `:298` | | Cut (copy, A21) | top | | **C** |
| Bar style: Hug / Float | `:331` | | Cut (copy) | Hug | | |
| Screen round corner | `:357` | fake rounded corners | Decide | when not fullscreen | taste, not need | **C** (founder: No) |

### General: 16 → 2

| Option | Where | Changes | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- | --- |
| Interface language | `GeneralConfig.qml:140` | UI language | Keep | | language | |
| Time format 24 h / 12 h | `:277` | clocks | Keep | | locale | |
| Volume protection (3) | `:21-55` | caps volume jumps | Cut (copy of Sound) | see Sound | | |
| Battery: low, critical, auto-suspend, suspend at, full warning (5) | `:63-125` | notices and suspend | Decide | 20 %, 5 %, on at 3 %, no full warning | engineering values | |
| AI: No / Yes / Local only | `:207` | AI policy | Cut here (A3d) | | lives on Privacy | |
| Sounds: battery, pomodoro (2) | `:238,:246` | play a sound | Decide | on | a timer that ends silently has failed; mute is the volume key | **C** (new users: off → on) |
| Second precision | `:261` | clocks tick seconds | Decide | off | calm | **C** (founder on) |
| Work safety (2) | `:310,:318` | hides images by keyword lists (`Config.qml:749-751`: "anime", "booru", …) | Cut the feature | | inherited from upstream; not fit for a product | |
| (feature) Generate translation with Gemini | `:168` | sends UI strings to Gemini | Cut | | a developer tool on a user page | |

### Bar: 17 → 1

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Automatically hide | `BarConfig.qml:66` | Keep | | small screens (hardware) | |
| Unread indicator shows a count | `:13` | Decide | dot | calm | **C** (founder: count) |
| Bar position | `:32` | Cut (A21) | top | | **C** |
| Corner style Hug / Float / Rect | `:93` | Decide | Hug | | |
| Group style Pills / Line | `:122` | Decide | Line (`borderless`) | calmer, and the founder's own | **C** (new users) |
| Glass bar over the wallpaper | `:143` | Decide | on | contrast is solved (`tests/test_bar_contrast.sh`) | |
| Tray: make icons pinned by default | `:157` | Decide | off | the one button lists the rest; Pin per app stays | **C** (founder on) |
| Tray: tint icons | `:166` | Decide | on | one tone on the bar | |
| Weather: Enable | `:179` | Cut (A3f) | | misplaced | |
| Desks: always numbers, app icons, tint icons (3) | `:193,:202,:211` | Decide | off, on, on | | **C** (founder: colour icons) |
| Desks: only those in use; how many shown (2) | `:220,:229` | Decide | in use | the founder's WIP edits `:235` | wait for the founder's commit |
| Desks: number delay | `:242` | Decide | 300 ms | | |
| Desks: number style Normal / Han / Roman | `:257` | Decide | Normal | Khmer digits are not offered (**unverified** whether wanted) | **C** (founder: Han) |
| Tooltips: click to show | `:286` | Decide | hover, with a dwell | one behaviour; also changes what a battery click does (`BatteryIndicator.qml:29`) | **C** (founder on) |

### Background: 34 → 1

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Wallpaper per workspace | `BackgroundConfig.qml:623` | Keep | | people use it; it already keeps the theme fixed (`scripts/colors/apply_wall.sh:2-3`) | |
| Parallax (4) | `:15-50` | Cut | off | motion without a job | **C** (founder: vertical, with panel) |
| Desktop clock (25 controls, 2 text fields): enable, placement, only when locked, style, locked style, 4 digital switches, 4 font sliders, font family, Gemini styling, sine cookie, sides, rotate, hour marks, digits, dial, 3 hands, date style, quote and its text | `:77-570` | Cut the desktop clock (A9); ship one lock clock | the lock clock in one style (the founder picks cookie or digital) | the bar has the time | **C** (founder customised 9 cookie keys) |
| Desktop weather (2) | `:580,:592` | Cut | | the island's Day shows weather | |

### Interface: 58 → 1

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Text size | `settings/interface/FontsSection.qml:27` | Keep | | accessibility | |
| Font families (7 text fields) | `FontsSection.qml:60-151` | Decide | shipped fonts | | |
| Cheat sheet (7): Super glyph, Mac symbols, Fn symbols, mouse symbols, split keys, 2 sizes | `CheatSheetSection.qml:14-98` | Decide | KOOMPI star, keycaps, 12 px | one sheet | **C** (founder: Mac, Fn and mouse symbols, split, 10 px) |
| Dock (4) | `DockSection.qml:11-39` | Cut (A13) | | | |
| Island: on, open on hover, tab (3) | `IslandSection.qml:12-32` | Decide | on, on, tab per B8 | the island is the one surface (decision 1) | |
| Lock screen (9): Hyprlock, lock at login, password to power, unlock keyring, centre clock, "Locked" text, shaped dots, blur, zoom | `LockScreenSection.qml:45-160` | Decide | Quickshell lock; no lock at login; off; on; on; on; on; on; 1.1 | one lock (A22) | |
| Notifications: timeout, force a monitor and its name (3) | `NotificationsSection.qml:11-40` | Decide | 7 s; the focused screen | | |
| Overlay (4) | `OverlaySection.qml:15-79` | Cut (A20) | | | |
| Region selector (7): window, layer and content hints, Lens shape, aim lines, circle stroke, padding | `RegionSelectorSection.qml:14-87` | Decide | windows and content; rectangle; aim lines on | | **C** (founder: layers on) |
| Right panel (10): keep loaded, plus 9 hot-corner settings | `SidebarsSection.qml:11-132` | Decide "keep loaded"; cut the corner (A14) | keep loaded on | | **C** |
| OSD timeout | `OsdSection.qml:11` | Decide | 1000 ms | | |
| Overview on/off | `OverviewSection.qml:11` | Cut | on | a role is not optional | |
| Wallpaper selector uses the system file picker | `WallpaperSelectorSection.qml:11` | Decide | KOOMPI picker | | |

### Displays: 8 → 6

| Option | Where | Verdict | Ship | Reason |
| --- | --- | --- | --- | --- |
| Brightness per monitor | `DisplaysConfig.qml:239` | Keep | | the only control for a second (DDC) screen |
| Scale | `:256` | Keep | | hardware |
| Refresh rate | `:264` | Keep | | hardware |
| Position | `:297` | Keep | | hardware |
| Night light: automatic schedule | `:329` | Keep | | people differ |
| Night light: colour temperature | `:337` | Keep | | comfort differs |
| Night light: on | `:320` | Cut (A5) | | the panel tile is the switch |
| Gamma | `:348` | Cut the feature | | brightness covers it (**unverified** for a screen with neither backlight nor DDC) |

### Input: 2 → 0, add 3

| Option | Where | Verdict | Ship | Reason |
| --- | --- | --- | --- | --- |
| On-screen keyboard pinned at startup | `InputConfig.qml:133` | Decide | off | |
| On-screen keyboard layout: English (US), German, Russian | `:146` | Decide | follow the keyboard layout | no Khmer is offered |
| *(to add)* keyboard layouts, pointer speed, natural scrolling | `:54-227` show them read-only and point at Hyprland's file | **Add** | | input is where people differ |

### Network 1 → 1, Bluetooth 2 → 1, Sound 7 → 4, Power 8 → 1, Privacy 2 → 2

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Wi-Fi on | `NetworkConfig.qml:15` | Keep | | the panel's "More settings" page | |
| Bluetooth on | `BluetoothConfig.qml:21` | Keep | | same | |
| Bluetooth: scan | `:30` | Decide | scan while the page is open | | |
| Output volume, output mute, input volume, input mute (4) | `SoundConfig.qml:21-110` | Keep | | hardware; input level lives only here | |
| Volume protection (3) | `:159-195` | Decide | on, 10 % per step, 99 % | nobody needs it off; the numbers are internal | **C** (new users: off → on; founder on) |
| Charge limit | `PowerConfig.qml:65` | Keep | | battery health, hardware | |
| Power profile | `:90` | Cut (A8) | | a mode, in the panel | |
| Power saver on battery | `:119` | Decide | on | | **C** (new users) |
| Battery thresholds (4) | `:143-185` | Decide | as General | | |
| Keep awake | `:190` | Cut (A8) | | a mode, in the panel | |
| AI features | `PrivacyConfig.qml:79` | Keep, made three-way (No / Yes / Local only) | | privacy | |
| Look up song lyrics online | `:97` | Keep | | privacy | |

### AI: 34 → 6

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Use ChatGPT when online | `settings/ai/ChatGptProvider.qml:303` | Keep | | privacy: questions go to OpenAI | |
| API keys | `settings/ai/ApiKeyProviders.qml` | Keep | | account | |
| Hand a whole task to an agent | `AiConfig.qml:194` | Keep | | safety: unsandboxed | |
| Let the agent run without asking | `:241` | Keep | | safety | |
| Commands you said yes to (revocable list) | `:254` | Keep | | safety | |
| Remember things between sessions | `settings/ai/MemorySection.qml:12` | Keep | | privacy | |
| Model: this machine / Remote | `AiConfig.qml:32` | Cut (A12) | Automatic | | |
| Model names and endpoints, remote format (5 fields) | `:53-118` | Cut to file only | | developer | |
| Temperature | `:120` | Decide | the model's default | | |
| Request deadline | `:135` | Decide | 180 s | | |
| Tool mode | `:158` | Decide | functions | | |
| Web search and page fetching | `:183` | Decide | on | local SearXNG | |
| Research: iterations, tool calls (2) | `:211,:222` | Decide | 5, 3 | | |
| System prompt editor | `:325` | Cut to file only | | developer | |
| Reopen the last conversation | `:340` | Decide | on | | |
| Fade replies in | `:348` | Decide | on | detail you can feel (the founder's) | **C** (new users) |
| Developer commands | `:356` | Cut to file only | off | | **C** (founder on) |
| Memory: auto recall, count, wait, embeddings, key id, daemon path, context window, summarise past, fraction, LiteRT port (8 controls, 2 fields) | `MemorySection.qml:23-144` | Decide | on, 4, 800 ms, local, auto | engineering; local is the private default | **C** (founder: window 128000, threshold 30000) |
| Custom endpoint form (2) | `settings/ai/EndpointForm.qml:90,105` | Cut to file only (`ai.extraModels`) | | developer | |

### Services: 22 → 2, Advanced: 7 → 0

| Option | Where | Verdict | Ship | Reason | Flag |
| --- | --- | --- | --- | --- | --- |
| Web search engine | `ServicesConfig.qml:229` | Keep, as a short list rather than a URL | | privacy | |
| Weather location: automatic (GPS) or a city (2 → 1) | `:268,:291` | Keep as one | | privacy | |
| System prompt (copy) | `:16` | Cut (A3e) | | | |
| Music recognition (2) | `:31,:42` | Decide | 16 s, 4 s | | |
| User agent | `:61` | Cut to file only | | | |
| Pixabay key | `:72-104` | Cut (A17) | Wikimedia | | |
| Resources polling | `:107` | Decide | 3 s | | |
| Save paths: videos, screenshots (2) | `:127,:137` | Decide | Videos; Pictures/Screenshots, also copied | | |
| Sloppy (Levenshtein) search | `:150` | Decide | off | the code calls it "very weird" (`Config.qml:644`) | **C** (founder on) |
| Search prefixes (6) | `:167-217` | Decide | shipped | `navigation.md` documents them | |
| Update checks, interval (2) | `:243,:251` | Decide | on, 6 h | | **C** (founder: 2 h) |
| Fahrenheit, weather polling (2) | `:276,:298` | Decide | from the locale; 10 min | | |
| Colour generation (7): shell, Qt, terminal, force dark, harmony, threshold, boost | `AdvancedConfig.qml:13-80` | Cut (D) | fixed palette | | **M** (D) |

### Options outside Settings

| Option | Where | Verdict | Ship | Flag |
| --- | --- | --- | --- | --- |
| Panel Edit: 7 optional tiles (screen recording, game mode, power profile, mic noise reduction, WARP, anti-flashbang, audio input) | `controlCenter/CcEditPage.qml`, `controlCenter.extraModules` | Decide | power profile where it runs; no others | **C** (founder shows all 7) |
| Panel pin (pin open, tile windows beside it) | `koompi/sidebarRight/SidebarRightContent.qml:200` | Cut | | |
| Island Day tile chooser (the pencil) | `island.widgets`, `DayTiles.qml` | Decide | weather and focus ("This week" repeats the month beside it) | the island belongs to another worker |
| Tray Pin / Unpin per app | `koompi/bar/SysTrayListRow.qml` | Keep | | |

### Config keys with no Settings control (141 of 333; the 20 per-desk wallpaper slots included)

| Block | Keys | Verdict |
| --- | --- | --- |
| Dead: read by nothing | 8: `overview.scale, rows, columns, orderRightLeft, orderBottomUp, centerIcons` (`Config.qml:584-589`, inert by its own comment), `apps.networkEthernet` (`:271`), `background.widgets.clock.cookie.dateInClock` (`:298`) | Delete now, free |
| Waffle only | 8: `waffles.*` (`:755-772`), `calendar.locale` (`:449`) | Go with A25 |
| Vertical bar only | 5: `bar.resources.*` (`:406-412`) | Go with A21 |
| Overlay, dock, desktop widgets | about 45 | Go with A20, A13, A9 |
| `workSafety.*` trigger lists | 3 | Cut with the feature |
| Engineering knobs: `interactions.*` (5), `hacks.*`, `search.nonAppResultDelay`, `resources.historyLength`, `bar.autoHide.*` sub-keys (4), `bar.floatStyleShadow`, `bar.showBackground` (off voids the contrast guarantee, `navigation.md:117`), `bar.topLeftIcon` (the logo is the logo), `bar.workspaces.useNerdFont`, `lock.blur.radius` | about 17 | Hard-code |
| User data and paths: wallpaper paths, `tray.pinnedItems/ignoredItems`, `launcher.pinnedApps`, `notifications.systemApps`, `language.translator.*` (the island's Translate picker writes these), `time.pomodoro.*`, `time.*Format`, `session.restore`, `apps.*` command overrides | the rest | Keep, file only |

**Unverified:** whether `config.json` keeps a key once `Config.qml` stops declaring it (the `JsonAdapter` rewrite). That decides whether a cut is reversible from the user's file, not whether it breaks anything.

## D. Wallpaper-driven colour

| # | Finding | Evidence | What replaces it, or what depends on it |
| --- | --- | --- | --- |
| D1 | **The founder's purple comes from his scheme setting**, not from code drift | live `config.json`: `appearance.palette.type: "scheme-fruit-salad"`, `accentColor: ""`; generated `~/.local/state/quickshell/user/generated/colors.json`: primary `#d2bbff`, background `#1c1015`, tertiary `#feb0d3` | A fixed palette (D5) |
| D2 | **It is frozen from an old wallpaper.** With per-desk wallpapers on (founder: on), a wallpaper change never re-themes. | `scripts/colors/apply_wall.sh:2-3,14-21` | Nothing; with a fixed palette this stops mattering |
| D3 | **A fresh install loses KOOMPI green on its first login.** The default seed is `#00A859` (`common/Config.qml:251`), but any wallpaper chosen without `--noswitch` clears it (`scripts/colors/switchwall.sh:427-431`), and the first run picks one (`services/FirstRunExperience.qml:31-33`). | verified in code, not run | Keep the seed always |
| D4 | **Where the rest of the colour comes from.** `switchwall.sh:219-357` runs matugen on the image (or the seed), scheme from `palette.type`; "auto" asks `scripts/colors/scheme_for_image.py:32-36` (neutral or tonal-spot by colourfulness). Matugen fans out to the shell (`colors.json` → `services/MaterialThemeLoader.qml` → `Appearance.m3colors`), Hyprland borders and group bar, hyprlock, fuzzel, GTK 3 and 4, KDE and qt6ct, konsole, zed (`dots/.config/matugen/config.toml:4-50`), VS Code (`scripts/colors/code/`), and terminal colours (`generate_colors_material.py` with the "harmony" settings). | | The same fan-out from one fixed seed |
| D5 | **Replacement: one calm palette.** Seed `#00A859`, Material tonal-spot (surfaces faintly green-grey, matching the bar's fixed `rgba(8,20,14,.85)`, `common/Appearance.qml:126-128`) or neutral, in dark and light. `switchwall.sh` uses the image for the wallpaper only: it never clears the seed and ignores `palette.type`. Optionally commit the two generated `colors.json` so the shell needs no matugen at runtime. | **unverified visually**: render both modes in a nested session and let the founder pick tonal-spot or neutral from pictures | |
| D6 | **Cream** comes from theme surfaces in light mode and the tooltip plate (`colTooltip` = `m3inverseSurface`, `common/Appearance.qml:208-209`), and the bar's popup cards (`.work/reports/audit-bar-hung.md` findings 1-2; jobs L, M and N moved the bar's own surfaces off the theme) | | Fixed by D5 for every surface still on the theme |
| D7 | **What goes with it** | Quick's scheme choice (`QuickConfig.qml:223`); Advanced, Colour generation, 7 options (`AdvancedConfig.qml:13-80`); `koompi theme scheme` and `koompi theme color` (`dots/.local/bin/koompi-theme`); `scheme_for_image.py`; keys `appearance.palette.*` (2) and `appearance.wallpaperTheming.*` (7); the desktop clock's Gemini styling | 16 options and 9 keys |
| D8 | **What depends on it** | 221 QML files read `Appearance.colors` or `m3colors` (1,078 reads): same code, new values. `BarScheme`'s flipped accent is built from `colPrimary` (`docs/agents/theming.md`), and `tests/test_bar_contrast.sh` checks the shipped schemes, so re-run it. Kiri's pill reads the accent from `$XDG_RUNTIME_DIR/koompi-bar-surface.json`. Tests `test_switchwall_noswitch.sh`, `test_switchwall_icon_theme.sh`. Apps (GTK, Qt, terminals, editors) change colour once. | |
| D9 | **Migration (M)** | Existing users keep their stored `palette.type` and `accentColor` (three-way merge, `sdata/install/update.sh:190-229`), and their generated files hold the old palette until `switchwall.sh` runs | A migration that regenerates once (`koompi theme regenerate`), after the code ignores the keys. No shell restart is needed, since `MaterialThemeLoader` watches the file. The founder is affected: Fruit Salad becomes green. |
| D10 | **Stays wallpaper-driven on purpose** | `services/BarTone.qml`: the bar's glass tint and text flip are measured from the wallpaper's luminance | Keep: that is legibility, not hue |

## Migrations and founder decisions

Needs a migration (**M**):

1. **A25, waffle.** A stored `panelFamily: "waffle"` loads no shell (`shell.qml:53`). Reset it to `"ii"`, or make the loader ignore the key.
2. **D9, fixed palette.** Regenerate colours once for existing users.
3. **A20, overlay notes.** Leave `~/.local/state/quickshell/user/notes.txt` in place, or append it to the to-do list (`todo.json`). Do not delete user text.

Silent changes to the founder's own setup (**C**; no breakage, tell him): the unread count, click-to-show tooltips, every tray app pinned, colour desk icons, Han numerals, second precision, transparency, screen rounding off, parallax, cheatsheet symbols, sloppy search, the 2 h update interval, all 7 optional panel tiles, developer commands, memory window numbers, and the cookie clock styling (the lock clock remains).

The founder decides before anything moves:

1. What the star opens (B1).
2. Whether the island tab (B8), which he asked for on 2026-12-03, gives way to the one-logo rule.
3. The clock or the bell as the panel's one door (A1).
4. xkb or Fcitx for the language indicator (A18).
5. The lock clock's one style (C, Background).
6. Tonal-spot or neutral, from rendered pictures (D5).
7. When his uncommitted `BarConfig.qml` and `waffle/taskView/TaskViewContent.qml` are committed, since cuts there wait for it.

## The ten cuts I would make first

1. **One door to the right panel: the clock.** It shows the date and carries the unread dot; the sliders glyph and the bell go (A1, B18-B20).
2. **The bar's hover popups for clock and battery go.** Their content is already on the island's Day page and the panel's Battery page; `Super+Ctrl+1..3` shrinks (A2, A4).
3. **Settings stops repeating itself.** Remove the seven internal copies, including the AI switch that can turn "Local only" into "Yes" (A3a-g).
4. **A fixed calm palette from KOOMPI green**, with a migration that regenerates once. Cut the scheme choice and the Colour generation page (D, 16 options).
5. **Cut the desktop clock and desktop weather.** The lock keeps its clock (A9, 29 options).
6. **Cut the widget overlay (`Super+G`)** and its 4 options, keeping the notes file (A20).
7. **Cut the dock** (A13, 4 options).
8. **Cut the duplicate chords and the ollama-only "AI summary" bind** (A6, A7).
9. **Take agent usage and the night-light and volume-muted lights off the bar** (B12, B13d, B13f; agent usage is probably invisible today anyway).
10. **Cut the waffle family and `Ctrl+Super+P`**, with the `panelFamily` migration, once the founder's waffle WIP is committed (A25).
