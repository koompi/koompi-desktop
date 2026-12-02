# S01 report: the right panel keeps one of each

Branch `worktree-agent-ae39e0106c8300e8a`, base `d67eb3eb9` (checked), worktree
`/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-ae39e0106c8300e8a`.
Nothing pushed, merged or deployed. No live-session command was run: every compositor and
qs run went through `.work/tools/heavy.sh`, or through hyprshot and shellshot, which take the lock themselves.

## Commits (base..HEAD)

| commit | what |
| --- | --- |
| `17e5345fb` | right panel: delete the panels, sliders and dialogs nothing loads (45 files, -2164) |
| `bfc545dc2` | right panel: the three files the old panels shared move to their users (3 `git mv` + 2 import lines) |
| `93ccd7df3` | config: drop sidebar.quickToggles and sidebar.quickSliders (+ Settings "Sliders", test_config_merge) |
| `e66b18e87` | install: drop migrate_quick_toggles with the list it maintained |
| `c9ab7ecec` | right panel: one header row, without the date (D3) |
| `84859cf1a` | right panel: one switch for Wi-Fi and Bluetooth, one Brightness slider (D4) |
| `2bb1a9959` | keys: drop Super+Shift+Alt+Comma, the second key to the right panel (D5) |
| `078ebdd98` | search: drop a comment that pointed at the deleted NotificationList.qml |
| `45cfb71a3` | tests: test_hypr_modes checks the one Game mode toggle left |
| `c17b5cb69` | tests: the right panel keeps one of each (new test) |

`git diff --stat d67eb3eb9..HEAD | tail -1`:
` 68 files changed, 155 insertions(+), 2630 deletions(-)`
Outside tests and docs: +70 -2502. Tests and docs: +85 -128.

## What changed (paths under `dots/.config/quickshell/koompi/` unless they start with `dots/`, `sdata/`, `docs/` or `tests/`)

- `modules/koompi/sidebarRight/SidebarRightContent.qml:146-200`: the header is one `RowLayout`. It holds the "Quick settings" title (`StyledText`, `Layout.fillWidth`, `elide: Text.ElideRight`), then `CcIconButton` Edit (`objectName: "cc-edit"`, opens the edit drawer), then the existing `ButtonGroup` with pin, Settings and Session in the same order and with the same tooltips. `SystemButtonRow` (the date pill: distro logo and `DateTime.fullDate`) is gone. The `quickToggles.classicStyle` import is gone, because `QuickToggleButton` now lives in this directory. The `brightnessMonitor:` binding on the Display page instance is gone (D4). The root `brightnessMonitor` property stays because `CcMainPage` still uses it. 272 lines.
- `modules/koompi/controlCenter/CcMainPage.qml`: the title row (base lines 112-128, "Quick settings" plus the Edit button) is removed; it moved into the header. The `openPage` signal stays for Display and Battery. 282 lines.
- `modules/koompi/controlCenter/CcWifiPage.qml:17-25`, `CcBluetoothPage.qml:17-25`: the heading `RowLayout { StyledText; CcSwitch }` is now a single `StyledText` with the same text ("Available networks"/"Wi-Fi is off", "Devices"/"Bluetooth is off") (D4).
- `modules/koompi/controlCenter/CcDisplayPage.qml:29-51`: the Brightness `WindowDialogSlider` and `property var brightnessMonitor` are gone. Night Light warmth and Gamma remain (D4).
- `modules/common/Config.qml`: removed `sidebar.quickToggles` (style, `android.columns`, `android.toggles`) and `sidebar.quickSliders` (enable, showMic, showVolume, showBrightness). `sidebar` (now at :663) keeps `keepRightSidebarLoaded`, `ai`, `cornerOpen`. The comment at :468 above `controlCenter.extraModules` was reworded so it no longer names `quickToggles`. 822 to 775 lines.
- `modules/settings/interface/SidebarsSection.qml`: the "Sliders" `ContentSubsection` (base 23-64) is gone. "Keep right sidebar loaded" and "Corner open" remain. Nothing was reworded.
- `services/Notifications.qml`: `showHistory()` (base 337-340) is gone (D5).
- `services/commandTree/Entries.qml:98-99`: deleted the two-line comment that pointed at `NotificationList.qml:55`.
- `modules/koompi/overlay/volumeMixer/VolumeMixer.qml`: dropped `import qs.modules.koompi.sidebarRight.volumeMixer`, because the two files now sit beside it.
- `dots/.config/hypr/hyprland/keybinds_shell_extra.lua`: the `SUPER + SHIFT + ALT + Comma` bind is gone. The header comment (:6-13) now says three of omarchy's five chords, and why two are absent: `Super+Ctrl+Comma` is `koompi toggle silent`, and `Super+Shift+Alt+Comma` would only open the right panel, which is `Super+N`. `luac -p` passes.
- `sdata/install/files.sh`: the `migrate_quick_toggles` comment block and function (87 lines) and its call in `install_files` are gone. `migrate_workspace_app_icons` stays (:47, called at :189). `bash -n` passes.
- `docs/agents/install.md:49` lists only `workspace-app-icons-v1`, and `:96` names the one inline fix that remains.
- `docs/navigation.md`:
  - Today paragraph (:44): "a header of one row, the Quick settings title, then Edit, pin, settings and power". It adds that the bar's clock shows the date.
  - "The quick settings" (:386): Edit is the pencil in the header.
  - The `Super+Shift+Alt+,` keyboard-map row is removed.
  - The sentence about `controlCenter.extraModules` being seeded from `sidebar.quickToggles.android.toggles` is kept.
- `docs/manual/05-the-strip-along-the-top.md`: removed the `Super+Shift+Alt+,` row from the toast-keys table. `:81` now reads "The right-hand panel, `Super+N`, keeps the history either way."
- `tests/test_config_merge.sh`: now reads `.sidebar.keepRightSidebarLoaded == false` from the real defaults dump. The made-up JSON in section 1 is untouched.
- `tests/test_hypr_modes.sh:41-46`: drops the `sidebarRight/quickToggles` path and the `classicStyle/GameMode.qml` entry. It still requires `modules/common/models/quickToggles/GameModeToggle.qml` to read `HyprlandModes.gameMode`. The `ok` line says "the Game mode toggle".
- `tests/test_install_reloads_shell.sh`: the header comment no longer names the function.
- `tests/test_notification_center.sh`, `tests/test_control_center.sh`: unchanged; both pass (below).

Config with no migration (step 4): I checked `dots/.local/share/koompi/libexec/update:242-266` myself. In `merge3`, a key the new defaults lack but the user has goes through `elif $user | has($k)` and is kept as is. Nothing is deleted, and nothing in `dots/` reads `sidebar.quickToggles` or `sidebar.quickSliders` any more (`grep -rn 'sidebar\.quick' dots/ sdata/` finds only the migration below). A stale value is therefore inert. `sdata/migrations/1791634581-control-center-modules.sh:13` still reads the user's own stored `.sidebar.quickToggles.android.toggles // []` and is untouched.

## Deleted (45 files in `17e5345fb`, plus `tests/test_quick_toggles_migration.sh`)

- `modules/koompi/sidebarRight/` (38 files):
  - `quickToggles/`: `AbstractQuickPanel.qml`, `AndroidQuickPanel.qml`, `ClassicQuickPanel.qml`.
  - `quickToggles/androidStyle/`, all 20 files: `AndroidAntiFlashbangToggle`, `AndroidAudioToggle`, `AndroidBluetoothToggle`, `AndroidCloudflareWarpToggle`, `AndroidColorPickerToggle`, `AndroidDarkModeToggle`, `AndroidEasyEffectsToggle`, `AndroidGameModeToggle`, `AndroidIdleInhibitorToggle`, `AndroidMicToggle`, `AndroidMusicRecognition`, `AndroidNetworkToggle`, `AndroidNightLightToggle`, `AndroidNotificationToggle`, `AndroidOnScreenKeyboardToggle`, `AndroidPowerProfileToggle`, `AndroidQuickToggleButton`, `AndroidScreenRecordToggle`, `AndroidScreenSnipToggle`, `AndroidToggleDelegateChooser`.
  - `quickToggles/classicStyle/`: `BluetoothToggle`, `CloudflareWarp`, `EasyEffectsToggle`, `GameMode`, `IdleInhibitor`, `NetworkToggle`, `NightLight`.
  - The rest: `QuickSliders.qml`, `ChargeLimitRow.qml`, `wifiNetworks/WifiDialog.qml`, `bluetoothDevices/BluetoothDialog.qml`, `volumeMixer/VolumeDialog.qml`, `nightLight/NightLightDialog.qml`, `notifications/NotificationList.qml`, `notifications/NotificationStatusButton.qml`.
- `modules/koompi/bar/weather/`: `WeatherBar.qml`, `WeatherCard.qml`, `WeatherPopup.qml`.
- `modules/common/models/quickToggles/AudioToggle.qml`, `ScreenRecordToggle.qml`.
- `modules/common/widgets/WindowDialogSeparator.qml`, `WindowDialogSectionHeader.qml`.
- `tests/test_quick_toggles_migration.sh`.

Before deleting, I re-ran each evidence grep at the base, including the waffle family. `GameModeToggle.qml` stays, because `controlCenter/CcExtras.qml` and waffle's `ActionCenterTogglesDelegateChooser.qml` use it.

The acceptance grep from the job file finds nothing at HEAD. The pipeline's last grep exits 1 with no output. The exclude filter, verbatim:
`grep -vE 'modules[./]waffle[./]|docs/design/|docs/brainstorm/|tests/test_config_merge\.sh|tests/test_notification_center\.sh|tests/test_right_panel_one_of_each\.sh'`

The other static acceptance items:
- `grep -c quickToggles Config.qml` prints `0`.
- `find .../sidebarRight -type f | wc -l` prints `8`: `SidebarRight.qml`, `SidebarRightContent.qml`, `SidebarDrawer.qml`, `QuickToggleButton.qml`, `notifications/NotificationCenter.qml`, `notifications/SystemGroup.qml`, `wifiNetworks/WifiNetworkItem.qml`, `bluetoothDevices/BluetoothDeviceItem.qml`.
- `Config.qml` is 775 lines, down from 822.
- `git diff d67eb3eb9..HEAD -- tests/file-length-allow.txt` is empty.

## Moved (`bfc545dc2`, paths and import lines only)

- `sidebarRight/quickToggles/classicStyle/QuickToggleButton.qml` to `sidebarRight/QuickToggleButton.qml` (R100). Import dropped at `SidebarRightContent.qml:12`.
- `sidebarRight/volumeMixer/VolumeDialogContent.qml` to `overlay/volumeMixer/VolumeDialogContent.qml` (R100).
- `sidebarRight/volumeMixer/VolumeMixerEntry.qml` to `overlay/volumeMixer/VolumeMixerEntry.qml` (R100). Import dropped at `overlay/volumeMixer/VolumeMixer.qml:9`.

The move commit loads on its own. A `shellshot.sh` run of a copy of `bfc545dc2` (with `ipc:sidebarRight open`, then `ipc:overlay toggle`) has no `is not a type`, `is not installed`, `TypeError` or `ReferenceError` in its qs.log. Its overlay shot draws the Volume Mixer (`/home/userx/.tmp/S01-handoff/shots/move/`).

## The new test, fail-first

`tests/test_right_panel_one_of_each.sh` is static and needs no compositor. It checks:
- the old paths are gone and the two moved files exist;
- the dead-name grep;
- `Config.qml` and `SidebarsSection.qml` name neither `quickToggles` nor `quickSliders`, and `files.sh` does not name `migrate_quick_toggles`;
- every QML file in `sidebarRight/` and `controlCenter/` is named by its type name in another shell file, with `//`, `/*` and `*` comment lines and trailing `//` comments stripped first;
- D3: no `DateTime.` in the header, exactly one `cc-edit`, a "Quick settings" title;
- D4: no `CcSwitch` in the Wi-Fi or Bluetooth page, and exactly 2 sliders, none titled Brightness, on the Display page;
- D5: no `showHistory` in `dots/.config/hypr` or `Notifications.qml`.

Before: the test was copied into a pristine `git archive d67eb3eb9` export. It printed 30 `FAIL` lines and exited 1 (`/home/userx/.tmp/S01-handoff/failfirst-base2.log`). The list includes the nine root files nothing names: BluetoothDialog, ChargeLimitRow, NightLightDialog, NotificationList, QuickSliders, AndroidQuickPanel, ClassicQuickPanel, VolumeDialog and WifiDialog. It also includes the dated header, the list switches, "the Display page has 3 sliders", the Brightness slider and the history chord. One check passes on base: "exactly one cc-edit" (base also has one, in `CcMainPage`).

After, at HEAD, exit 0:
```
ok   the old panels, sliders, dialogs, flat list and bar weather are gone, and nothing names them
ok   no quickToggles or quickSliders config, no Sliders switches, no install-time toggle fix
ok   every QML file in sidebarRight/ and controlCenter/ is named by another file
ok   the header is the title, Edit and the three buttons, with no date (D3)
ok   no second Wi-Fi or Bluetooth switch, no second Brightness slider (D4)
ok   no notification-history chord or IPC function (D5)
```

## Acceptance tests (worktree, through heavy.sh, with run.sh's own per-test environment)

`/home/userx/.tmp/S01-handoff/accept.log`: 17 passed, 4 failed.
- These pass: `test_right_panel_one_of_each`, `test_control_center`, `test_notification_center`, `test_notification_file_actions`, `test_sidebar_drawer_binds`, `test_bar_wiring`, `test_bar_status_clickable`, `test_panel_under_bar`, `test_pinned_panel_focus`, `test_config_merge`, `test_control_center_migration`, `test_hypr_modes`, `test_power_profile`, `test_install_reloads_shell`, `test_motion`, `test_keyboard_focus_gated`, `test_bar_keys`.
- `test_control_center` and `test_notification_center` pass unchanged: no expectation had to move, and `controls "0/3"` holds.
- `test_file_length` fails only with: `dots/.local/share/koompi/libexec/update grew from 688 to 701 lines`. That is the base failure the coordinator named (fixed on dev at `b2ed36c4d`). No file of mine is reported.
- Three tests I do not own fail, and the job's changes cause it. I did not commit fixes for them. Patches are in `/home/userx/.tmp/S01-handoff/`:
  - `test_notification_read_state.sh`: `FAIL: the panel header does not show DateTime.fullDate`. Its static check asserts the date pill that D3 removes. Patch `test_notification_read_state.patch` inverts it to "header shows no date", keeps the uptime/reload check, and fixes the header comment.
  - `test_toggle_cli.sh`: `FAIL: expected 4 notification hl.bind(... found 3`, plus `not every notification bind has a description`. D5 removes the fourth chord. Patch `test_toggle_cli.patch` changes 4 to 3 in the two counts, the comment and the `ok` line.
  - `test_icon_plate_sites.sh`: `FAIL: modules/koompi/sidebarRight/volumeMixer/VolumeMixerEntry.qml is gone`. Patch `test_icon_plate_sites.patch` points it at `modules/koompi/overlay/volumeMixer/VolumeMixerEntry.qml`.
- With the three patches applied to an export of HEAD, all three pass through heavy.sh (`patched.log`: 3 passed, 0 failed), including `test_notification_read_state`'s live KWin part. `test_toggle_cli` and `test_icon_plate_sites` also passed with the patches applied temporarily in the worktree. I then ran `git checkout --` on those files; the tree is clean.

## Full suite

`heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` in the worktree at `c17b5cb69` (`/home/userx/.tmp/S01-handoff/suite.log`):
```
232 passed, 2 skipped, 6 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_file_length.sh test_icon_plate_sites.sh test_notification_read_state.sh test_shell_services.sh test_toggle_cli.sh
```
Against the baseline at `d67eb3eb9` (235 passed, 2 skipped, 3 failed; 240 tests then and now, because one test was deleted and one added):
- `test_audiod_no_socket` and `test_shell_services` fail as in the baseline (`FAIL: audiod does not build`).
- `test_file_length` fails as in the baseline, only on `dots/.local/share/koompi/libexec/update grew from 688 to 701 lines`.
- `test_icon_plate_sites`, `test_notification_read_state` and `test_toggle_cli` are the three unowned tests above. Each passes with its patch.

No other failure.

## Shell load and screenshots

The trees were copies at the base (`tree-before*`) and at HEAD (`tree-after*`). The settings variants move `SidebarsSection {}` first in `InterfaceConfig.qml`; that file is identical at base and HEAD. Shots are in `/home/userx/.tmp/S01-handoff/shots/{before,after}-{dark,light,1366}/`. hyprshot output is a real 1920x1200; shellshot output is 1366x768.

The first after run used `git archive` trees. Those lack the `modules/common/widgets/shapes` submodule (pinned at `e31ec4cb` at base and HEAD), so qs failed with `module "qs.modules.common.widgets.shapes" is not installed`. That run is kept as `after-*-nosubmodule` for the record. I copied the submodule's checkout into the scratch trees and retook dark and light.

None of the retaken qs.logs (`after-dark`, `after-light`, `after-1366`) has `is not a type`, `is not installed`, `TypeError` or `ReferenceError`, with the panel opened and `ipc:overlay toggle`.

What I saw, before and then after:
- `panel`:
  - Before: two header rows, the date pill with pin/settings/power, then "Quick settings" and the pencil.
  - After: one row, "Quick settings" on the left, then the pencil, then the pin/settings/power pill. Below it are the tiles, Brightness and Volume, the two notifications and Clear all. Nothing is clipped at either end, in dark and light.
- `panel-khmer`: no `km_KH.json` ships (`docs/agents/translations.md`: "There is no km_KH.json"), and no locale translates "Quick settings". The Khmer step therefore seeds a scratch generated translation in the nested HOME only (`$HOME/.config/koompi/translations/km_KH.json`, source `/home/userx/.tmp/S01-handoff/seed/km_KH.json`). It has a deliberately long title plus three tile and button strings.
  - Before (light): the long title runs into the pencil.
  - After (dark and light): the title elides with "..." before the pencil.
  - `before-dark/panel-khmer.png` was taken before the scratch translation existed and shows English.
- `wifi-list`: before, the heading was "Wi-Fi is off" with a switch at its right end. After, it is "Wi-Fi is off" with no switch. The tile above still carries the toggle disc.
- `bluetooth-list`: the nested session has no Bluetooth adapter. There is no Bluetooth tile before or after, and `controlCenter module bluetooth` opens nothing. I could not take a shot of the Bluetooth list.
- `display`: before, Night Light, Automatic, warmth, Brightness, Gamma and the link. After, Night Light, Automatic, warmth, Gamma and the link, with no gap where Brightness was, in dark and light.
- `overlay-mixer`: the Volume Mixer widget (Output/Input tabs, "No applications", device picker) draws the same before and after.
- `settings-sidebars`: before, "Keep right sidebar loaded", the "Sliders" group (Enable, Brightness, Volume, Microphone), then "Corner open". After, there is no Sliders group; "Corner open" follows directly. Taken in dark and light.
- `1366 panel` / `panel-wifi-open`: after, the panel fits with the one-row header. With Wi-Fi open, the column scrolls (Brightness and Volume are pushed below), as on base.

## Strings

- Added: none. "Quick settings" and "Edit the optional modules" moved from `CcMainPage` to `SidebarRightContent` unchanged.
- Orphaned (the last `Translation.tr` use was deleted): 27 strings. I computed them from the `-` lines of `git diff d67eb3eb9..HEAD -- dots`, keeping literals that no `.qml`/`.js` under the shell tree still names. `translations/*.json` is untouched.
  - `%1 notifications`
  - `<b>Dims screen content</b> as needed.<br><br>Pros: Immediately responsive<br>Cons: Expensive and can hurt color accuracy<br><br><i>Uses a Hyprland screen shader</i>`
  - `Adapts the <b>display (physical screen) brightness</b><br><br>Pros: Less expensive, retains colors<br>Cons: Not immediately responsive<br><br><i>Adjusts display brightness after each Hyprland IPC event</i>`
  - `Audio output`
  - `Audio output | Right-click for volume mixer & device selector`
  - `Bluetooth devices`
  - `Brightness adjustment`
  - `Connect to Wi-Fi`
  - `Content adjustment`
  - `Details`
  - `EasyEffects | Right-click to configure`
  - `Feels like %1`
  - `Humidity`
  - `Last refresh: %1`
  - `Night Light | Right-click to toggle Auto mode`
  - `Nothing`
  - `Precipitation`
  - `Pressure`
  - `Refreshing (manually triggered)`
  - `Screen record`
  - `Sliders`
  - `Sunrise`
  - `Sunset`
  - `UV Index`
  - `Unmuted`
  - `Visibility`
  - `Wind`
- Still used elsewhere, so not orphaned: "Microphone", "Brightness", "Volume", "Enable".

## (D) steps

- D3, done. The date pill is gone. The header is one row: title, Edit (`cc-edit`), then pin, Settings and Session, in their old order with their old tooltips. `test_control_center` passes unchanged. One behaviour moved with the Edit button, which I read from the code and did not drive in a session: Edit is now outside `CcMainPage`, so Up from the Wi-Fi tile finds no stop above it in `CcMainPage.navigate`. The panel's root handler then walks the focus chain backwards to Session, the last header button. Before, it went to Edit inside `CcMainPage`.
- D4, done. There is no `CcSwitch` in the Wi-Fi or Bluetooth heading, and no Brightness slider or `brightnessMonitor` on the Display page or its instance.
- D5, done. The bind, `showHistory`, the navigation.md keyboard-map row and the manual 05 row are gone, and the lua header comment is fixed.

## Not done, or for the lead

- Unowned tests broken by D3, D5 and the move: `test_notification_read_state.sh`, `test_toggle_cli.sh` and `test_icon_plate_sites.sh`. Their patches are in `/home/userx/.tmp/S01-handoff/*.patch`, tested and uncommitted; I do not own those files.
- The Bluetooth list shot was not possible: the nested session has no adapter.
- I saw two things outside my sections and left them alone:
  - `docs/manual/07-getting-online.md:11` ("The switch at the row's right end") was already stale on base and is not my file.
  - navigation.md's Phase 2 row (about line 549) mentions "date", but it is in S02's part of the file.
