# S01: The right panel keeps one of each

Design: `docs/design/sidebars-2026-12.md` sections 2.1, 3 (rows R1 to R10), 4.1, 5 and 7. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 1. Depends on: nothing. Runs beside S02; the shared files are `docs/navigation.md` and `docs/manual/05-the-strip-along-the-top.md`, by section.

## Goal

The right panel (`Super+N`) already draws one implementation of everything: the `controlCenter/Cc*.qml` head and `sidebarRight/notifications/NotificationCenter.qml`. This job deletes the older panels, toggles, sliders and dialogs that nothing loads, the Settings switches and config keys that only configure them, the installer step that maintains their list, and three controls the live panel shows twice. Nothing is added.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- `modules/koompi/sidebarRight/**`
- `modules/koompi/controlCenter/CcMainPage.qml` (the title row only, D3), `CcWifiPage.qml`, `CcBluetoothPage.qml`, `CcDisplayPage.qml` (D4)
- `modules/koompi/overlay/volumeMixer/**` (two files move in; one import line in `VolumeMixer.qml`)
- delete `modules/koompi/bar/weather/**`
- delete `modules/common/models/quickToggles/AudioToggle.qml`, `ScreenRecordToggle.qml`
- delete `modules/common/widgets/WindowDialogSeparator.qml`, `WindowDialogSectionHeader.qml`
- `modules/common/Config.qml`: the `sidebar.quickToggles` and `sidebar.quickSliders` blocks only
- `modules/settings/interface/SidebarsSection.qml`
- `services/commandTree/Entries.qml`: the comment at lines 98-99 only
- `services/Notifications.qml`: `showHistory` only (D5)

Elsewhere:

- `dots/.config/hypr/hyprland/keybinds_shell_extra.lua`: the `SUPER + SHIFT + ALT + Comma` bind only (D5)
- `sdata/install/files.sh`: `migrate_quick_toggles` and its call
- `docs/agents/install.md`: lines 49 and 96
- `docs/navigation.md`: the Today paragraph (lines 44-48), "The quick settings", the `Super+Shift+Alt+,` row of the keyboard map. Not the Workspaces section, not anything that names the left sidebar or `Super+A` (S02).
- `docs/manual/05-the-strip-along-the-top.md`: the toast keys table near line 79. Not "The left end" (S02).
- delete `tests/test_quick_toggles_migration.sh`
- `tests/test_config_merge.sh`, `test_hypr_modes.sh`, `test_install_reloads_shell.sh` (a comment), `test_notification_center.sh`, `test_control_center.sh`
- new `tests/test_right_panel_one_of_each.sh`

Not yours: `modules/koompi/sidebarLeft/**`, `modules/koompi/intelligence/**`, `GlobalStates.qml`, `panelFamilies/**`, `hypr/hyprland/keybinds.lua`, `hypr/hyprland/rules.lua`, `modules/waffle/**`, `sdata/migrations/**` (the control-center-modules migration stays as it is), `tests/test_control_center_migration.sh`, `translations/*.json`.

## Evidence (at `1f060ace9`)

- `sidebarRight/SidebarRightContent.qml:10-12` imports `controlCenter`, `sidebarRight.notifications` and `quickToggles.classicStyle`, and from the last one uses only `QuickToggleButton` (lines 275, 283, 294). Its body is `CcMainPage` and `NotificationCenter` (167-176) and three pages in `SidebarDrawer` (180-224).
- No file in the tree names `AndroidQuickPanel`, `ClassicQuickPanel`, `QuickSliders`, `ChargeLimitRow`, `WifiDialog`, `BluetoothDialog`, `VolumeDialog` (as a whole word), `NightLightDialog` or `WeatherBar`. `AbstractQuickPanel` is named only by the two panels. `androidStyle/*` is imported only by `AndroidQuickPanel.qml:8`. The classic toggles other than `QuickToggleButton` are used only by `ClassicQuickPanel.qml:22-36`.
- `notifications/NotificationList.qml` is named only in a comment (`services/commandTree/Entries.qml:99`); `NotificationStatusButton.qml` is used only by `NotificationList.qml:50-63`. `NotificationCenter.qml` uses `NotificationGroup` and `SystemGroup`.
- `volumeMixer/VolumeDialogContent.qml` and `VolumeMixerEntry.qml` are used only through `overlay/volumeMixer/VolumeMixer.qml:9,72`.
- `wifiNetworks/WifiNetworkItem.qml` and `bluetoothDevices/BluetoothDeviceItem.qml` are used by `controlCenter/CcWifiPage.qml:6,49` and `CcBluetoothPage.qml:5,50`. They stay where they are. The waffle family has its own `BluetoothDeviceItem.qml`.
- `Config.options.sidebar.quickSliders` is read only at `sidebarRight/QuickSliders.qml:40,71,87` and written only at `modules/settings/interface/SidebarsSection.qml:23-64`. `Config.options.sidebar.quickToggles` is read only at `androidStyle/AndroidQuickToggleButton.qml:194-235` and `AndroidQuickPanel.qml:30,37`. Defaults: `modules/common/Config.qml:680-726`.
- `sdata/install/files.sh:103-188` is `migrate_quick_toggles`; it reads the shipped list out of `Config.qml` with `sed` (137-141) and is called at 277.
- `tests/test_config_merge.sh:126` reads `.sidebar.quickSliders.enable` from the real defaults dump. Its lines 41-56 use `quickSliders` as a key in made-up JSON, which is independent of the tree.
- `tests/test_hypr_modes.sh:41,44` name `sidebarRight/quickToggles` and `classicStyle/GameMode.qml`.
- The date twice: `bar/ClockWidget.qml:43` and `SidebarRightContent.qml:241-262`.
- A second switch: `CcWifiPage.qml:28-33` and `CcBluetoothPage.qml:28-33`, under tiles that carry the switch already (`CcMainPage.qml:137-166`, `hasSwitch: true`).
- Brightness twice: `CcMainPage.qml:264-272` and `CcDisplayPage.qml:44-51`.
- `WindowDialogSeparator` and `WindowDialogSectionHeader` are used only by the four dialogs. `WindowDialogSlider` is still used by `CcDisplayPage.qml`; `WindowDialog`, `WindowDialogTitle`, `WindowDialogButtonRow` and `WindowDialogParagraph` by the polkit prompt and the memory browser. Those stay.
- `hypr/hyprland/keybinds_shell_extra.lua:21-22` binds `SUPER + SHIFT + ALT + Comma` to `notifications showHistory`, which is `services/Notifications.qml:337-340` and only sets `sidebarRightOpen`.

Re-run each grep at your base before you delete (CONTRACT, "Before you delete a file as unused").

## Do

1. **Delete the dead panel code.** In `sidebarRight/`: `quickToggles/AbstractQuickPanel.qml`, `AndroidQuickPanel.qml`, `ClassicQuickPanel.qml`; all of `quickToggles/androidStyle/`; from `quickToggles/classicStyle/` the seven files `BluetoothToggle`, `CloudflareWarp`, `EasyEffectsToggle`, `GameMode`, `IdleInhibitor`, `NetworkToggle`, `NightLight`; `QuickSliders.qml`; `ChargeLimitRow.qml`; `wifiNetworks/WifiDialog.qml`; `bluetoothDevices/BluetoothDialog.qml`; `volumeMixer/VolumeDialog.qml`; `nightLight/NightLightDialog.qml` (the directory goes with it); `notifications/NotificationList.qml`; `notifications/NotificationStatusButton.qml`.
2. **Move what is left of those directories.**
   - `git mv` `quickToggles/classicStyle/QuickToggleButton.qml` to `sidebarRight/QuickToggleButton.qml`; drop the import at `SidebarRightContent.qml:12`. `sidebarRight/quickToggles/` no longer exists.
   - `git mv` `volumeMixer/VolumeDialogContent.qml` and `VolumeMixerEntry.qml` to `modules/koompi/overlay/volumeMixer/`; drop the import at `overlay/volumeMixer/VolumeMixer.qml:9`. `sidebarRight/volumeMixer/` no longer exists.
3. **Delete what only the dead code used.** `modules/koompi/bar/weather/` (three files); `modules/common/models/quickToggles/AudioToggle.qml` and `ScreenRecordToggle.qml`; `modules/common/widgets/WindowDialogSeparator.qml` and `WindowDialogSectionHeader.qml`. Check the waffle family for each name first.
4. **Config.** Remove the `quickToggles` and `quickSliders` objects from `sidebar` in `Config.qml`. `sidebar` keeps `keepRightSidebarLoaded`, `ai` and `cornerOpen`. No migration: the defaults merge keeps a user's stale value and nothing reads it (design doc, section 7). Say so in the report after checking `dots/.local/share/koompi/libexec/update:242-266` yourself.
5. **Settings.** In `SidebarsSection.qml` remove the "Sliders" subsection (lines 23-64). Keep "Keep right sidebar loaded" and "Corner open". Do not reword the section: S02 removes the left sidebar, and the remaining strings ("sidebars") are the lead's to adjust at merge if they read wrong.
6. **Installer.** In `sdata/install/files.sh` delete `migrate_quick_toggles` with its comment block, and its call in `install_files`. Leave `migrate_workspace_app_icons`. In `docs/agents/install.md` take `quick-toggles-v1` out of line 49 and the function out of line 96 (one inline fix remains). Delete `tests/test_quick_toggles_migration.sh`. In `tests/test_install_reloads_shell.sh` reword the header comment so it no longer names the function. Do not touch `sdata/migrations/1791634581-control-center-modules.sh`: it reads the user's own stored list and still has to.
7. **The header (D3).** In `SidebarRightContent.qml` remove `SystemButtonRow`'s date pill (the logo and `DateTime.fullDate`, lines 229-263). The header becomes one row: the "Quick settings" title on the left, then Edit, pin, Settings, Session on the right. The simplest shape that does this is yours to choose, with two constraints: the Edit button keeps `objectName: "cc-edit"` and the three `QuickToggleButton`s keep their order and tooltips, because `tests/test_control_center.sh` and `test_notification_center.sh` find them. If the title row in `CcMainPage.qml:112-128` has to give up its title or its Edit button to the header, that file is yours for those lines. Arrow-key and Tab order must still start at the header and reach the Wi-Fi tile.
8. **The doubled switches (D4).** Remove the `CcSwitch` from the heading of `CcWifiPage.qml` (28-33) and `CcBluetoothPage.qml` (28-33). The heading text stays ("Available networks" or "Wi-Fi is off"; "Devices" or "Bluetooth is off"). The tile's disc is the switch.
9. **The doubled slider (D4).** Remove the Brightness `WindowDialogSlider` from `CcDisplayPage.qml` (44-51). If `brightnessMonitor` is then unused on that page, remove the property and its binding at `SidebarRightContent.qml:201-204`.
10. **The second key (D5).** Delete the `SUPER + SHIFT + ALT + Comma` bind in `keybinds_shell_extra.lua` and `showHistory` in `services/Notifications.qml`. Fix the file's header comment if it counts the chords.
11. **Comments and docs.**
    - `services/commandTree/Entries.qml:98-99`: the comment points at the deleted `NotificationList.qml:55`. Point it at what flips the same switch now (`controlCenter/CcMainPage.qml`, the `cc-dnd` tile) or delete it.
    - `docs/navigation.md`: the Today paragraph says the header carries "today's date, pin, settings and power" (D3); "The quick settings" describes the head (Edit's place, D3; the lists' own switch if it is mentioned, D4); the keyboard map row for `Super+Shift+Alt+,` goes (D5). Keep the sentence about `controlCenter.extraModules` being seeded from `sidebar.quickToggles.android.toggles`: that migration still exists.
    - `docs/manual/05-the-strip-along-the-top.md`: the `Super+Shift+Alt+,` row (D5).

## Deletes

- 38 files in `modules/koompi/sidebarRight/`, 1,867 lines
- `modules/koompi/bar/weather/` (3 files, 221 lines)
- 2 toggle models (43 lines), 2 dialog widgets (30 lines)
- `tests/test_quick_toggles_migration.sh` (113 lines)
- `migrate_quick_toggles` (about 87 lines of `sdata/install/files.sh`)
- config keys `sidebar.quickToggles.{style,android.columns,android.toggles}` and `sidebar.quickSliders.{enable,showMic,showVolume,showBrightness}` (about 47 lines of `Config.qml`); stale values are inert; no migration
- Settings, Interface, Sidebars, "Sliders" (about 42 lines)
- the date pill, two list switches, one slider, one bind and one IPC function

Give the real totals in the report from `git diff --stat <base>..HEAD | tail -1`. The expectation is about 2,500 lines out and under 150 in, tests included.

Strings whose last use you delete: the design doc's section 8 has the list a script produced. Check it against your diff and report the real list.

## Tests to add (fail on `dev` first)

`tests/test_right_panel_one_of_each.sh`, static, no compositor:

- none of these exist: `sidebarRight/quickToggles`, `sidebarRight/QuickSliders.qml`, `sidebarRight/ChargeLimitRow.qml`, `sidebarRight/nightLight`, `sidebarRight/volumeMixer`, `sidebarRight/wifiNetworks/WifiDialog.qml`, `sidebarRight/bluetoothDevices/BluetoothDialog.qml`, `sidebarRight/notifications/NotificationList.qml`, `bar/weather`;
- `Config.qml` names neither `quickToggles` nor `quickSliders`, and `SidebarsSection.qml` names neither;
- `sdata/install/files.sh` does not name `migrate_quick_toggles`;
- every QML file left under `modules/koompi/sidebarRight/` and `modules/koompi/controlCenter/` is named, by its type name, in at least one other file of the shell tree. This is the check that would have caught the dead panels; write it so a comment does not count as a use;
- (D4) `CcWifiPage.qml` and `CcBluetoothPage.qml` contain no `CcSwitch`; `CcDisplayPage.qml` contains one slider fewer than on `dev` and none titled "Brightness";
- (D5) no file under `dots/.config/hypr` binds a chord to `showHistory`.

Update:

- `tests/test_config_merge.sh:126`: read a default that still exists and is not likely to move, for example `.sidebar.keepRightSidebarLoaded == false`. Leave the made-up JSON in section 1 alone.
- `tests/test_hypr_modes.sh:41-46`: drop the `sidebarRight/quickToggles` path and the `classicStyle/GameMode.qml` entry; the model in `modules/common/models/quickToggles/GameModeToggle.qml` still has to read `HyprlandModes.gameMode`. Fix the closing `ok` line, which says "both".
- `tests/test_notification_center.sh`: line 16 and the probe at line 91 stay valid; change them only if the header change (D3) moves what they count. The expectation `controls "0/3"` (three header buttons) must still hold.
- `tests/test_control_center.sh`: it must pass. Change it only where D3 moved `cc-edit` in the focus order or D4 removed something it reads; say exactly which expectations changed and why.

## Acceptance (the lead re-runs these)

- `tests/test_right_panel_one_of_each.sh` passes, and fails on the base commit.
- `tests/test_control_center.sh`, `test_notification_center.sh`, `test_notification_read_state.sh`, `test_notification_file_actions.sh`, `test_sidebar_drawer_binds.sh`, `test_bar_wiring.sh`, `test_bar_status_clickable.sh`, `test_panel_under_bar.sh`, `test_pinned_panel_focus.sh`, `test_config_merge.sh`, `test_control_center_migration.sh`, `test_hypr_modes.sh`, `test_power_profile.sh`, `test_install_reloads_shell.sh`, `test_file_length.sh`, `test_motion.sh`, `test_keyboard_focus_gated.sh`, `test_bar_keys.sh` pass.
- This finds nothing:
  `grep -rnE 'AndroidQuickPanel|ClassicQuickPanel|AbstractQuickPanel|QuickSliders|quickSliders|androidStyle|classicStyle|WifiDialog|BluetoothDialog|NightLightDialog|VolumeDialog\b|ChargeLimitRow|NotificationStatusButton|NotificationList\b|WeatherBar|WeatherPopup|WeatherCard|WindowDialogSeparator|WindowDialogSectionHeader|migrate_quick_toggles|quick-toggles-v1' dots sdata tests docs | grep -vE 'modules[./]waffle[./]|docs/design/|docs/brainstorm/|tests/test_config_merge\.sh|tests/test_notification_center\.sh|tests/test_right_panel_one_of_each\.sh'`
- `grep -c 'quickToggles' dots/.config/quickshell/koompi/modules/common/Config.qml` prints 0.
- `find dots/.config/quickshell/koompi/modules/koompi/sidebarRight -type f | wc -l` prints 8 (it is 48 on `dev`: 38 deleted, 2 moved out): `SidebarRight.qml`, `SidebarRightContent.qml`, `SidebarDrawer.qml`, `QuickToggleButton.qml`, `notifications/NotificationCenter.qml`, `notifications/SystemGroup.qml`, `wifiNetworks/WifiNetworkItem.qml`, `bluetoothDevices/BluetoothDeviceItem.qml`. If your count differs, list the files and why.
- The shell loads: no `is not a type`, `is not installed`, `TypeError` or `ReferenceError` in a `shellshot.sh` run's `qs.log`, with the right panel opened and the widget overlay opened (`ipc:overlay toggle`), whose volume mixer now imports its own directory.
- `Config.qml` is shorter and `tests/file-length-allow.txt` is unchanged.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/S01-hypr 1920x1200`, dark and light, and a `before` of each from the base commit:

- `panel`: `ipc:sidebarRight open`. One header row (D3), tiles, two sliders, notifications; nothing clipped at the header's ends; the title does not collide with the buttons.
- `panel-khmer`: the same with the shell in Khmer; the title elides before it reaches the buttons.
- `wifi-list`: `ipc:controlCenter module wifi`. The list's heading has text and no switch (D4); the tile above shows the switch.
- `bluetooth-list`: the same for Bluetooth, if the nested session has an adapter; say if it does not.
- `display`: `ipc:controlCenter module display`. Night Light, Automatic, warmth, gamma, the link; no Brightness slider (D4); no empty gap where it was.
- `overlay-mixer`: the widget overlay with the volume mixer shown. It draws as on `dev`.
- `settings-sidebars`: Settings, Interface, the Sidebars section. No "Sliders" group.

`shellshot.sh ... 1366x768`: `panel` fits and scrolls as on `dev`.

## Out of scope

Renaming `controlCenter/` or `sidebarRight/`. The `controlCenter` IPC alias and the unbound shortcuts. Merging the Sound tile with the Volume slider. The bar's popups and its three targets for this panel. `sidebar.keepRightSidebarLoaded`. Anything that names the left sidebar or the assistant (S02). `modules/common/models/AdaptedMaterialScheme.qml`.
