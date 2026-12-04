# I. The tray in one button, every app named: report

- Worktree: `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-ac63a6afd6c0e954e`
- Branch: `worktree-agent-ac63a6afd6c0e954e`
- Base: `8577b8aa5`. HEAD: `380ce55dd`.
- Not pushed, merged or deployed. No `git stash`. Nothing touched the live session.

Commits, oldest first:

| Commit | Subject |
|---|---|
| `466efac04` | bar: the tray icon's reader in its own file |
| `4e4d8e166` | tray: the pin list names the apps on the bar, Fcitx alone by default |
| `8e5a6d395` | bar: the tray in one button, every app named |
| `2be4a52df` | tray: an app that quits just leaves the bar and the list |
| `380ce55dd` | bar: the tray's chevron as wide as the bell, its dot clear of the arm |

```
$ git diff --stat 8577b8aa5..HEAD | tail -1
 10 files changed, 1602 insertions(+), 107 deletions(-)

$ git diff --name-only 8577b8aa5..HEAD
dots/.config/quickshell/koompi/modules/common/Config.qml
dots/.config/quickshell/koompi/modules/koompi/bar/SysTray.qml
dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayButton.qml
dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayItem.qml
dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayList.qml
dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayListRow.qml
dots/.config/quickshell/koompi/modules/koompi/bar/TrayIconSampler.qml
dots/.config/quickshell/koompi/services/TrayService.qml
tests/test_config_merge.sh
tests/test_tray_one_button.sh
```

None of the founder's nine files is in the diff: `03-desks.md`, `navigation.md`, `init.lua`, `variables.lua`, `WindowActionsMenu.qml`, `Workspaces.qml`, `BarConfig.qml`, `TaskViewContent.qml` and `test_desk_walk_bounded.sh` are all absent. Every changed file is one the job owns.

The following were not touched:

- `SysTrayMenu.qml` and `SysTrayMenuEntry.qml`
- `BarContent.qml`
- `tests/test_tray_icon_tint.sh`: it passes unchanged, because no assertion in it was about the row
- `translations/*.json`
- the island, `BarCutFill.qml` and waffle

## What the bar does now

- **The bar:** the pinned apps, tinted by G's rules as before, then one chevron button. By default only Fcitx is pinned.
- **The list:** it hangs under the button. It is cut from the bar's glass, as a `quickshell:barMenu` layer flush with the bar, like `GlobalMenuPopup`. Each row has:
  - the app's icon, in its own colours
  - the app's name
  - a Pin button
  - a menu button, on apps that have a menu
- **The rows:**
  - A click on a row does what a click on the icon did: it activates the app, or opens its menu if the app only has a menu.
  - A right-click, or the row's menu button, opens the app's own menu beside the row.
- **Keys:** Up and Down move. Enter acts. Esc closes the app's menu first, then the list. A click outside closes both.
- **Pin and Unpin:** Pin moves the app onto the bar on `elementMove`, with no jump. Unpin, from the icon's own menu on the bar, moves it back.
- **Attention:** an app in the list asking for attention puts a dot on the button.
- **Nothing to list:** the button shrinks away on the same move role, and an open list closes.

## What changed and why (file:line)

### `466efac04`: the icon reader moves out

- `modules/koompi/bar/TrayIconSampler.qml:1-64` (new): G's pixel reader, moved verbatim out of `SysTrayItem.qml`. It is the Canvas that reads an icon once per picture the app sends, and returns `{glyph, low, high}`.
  - Why: the list's rows must tell a glyph from a picture by exactly the bar's rule, and a copy would drift.
- `modules/koompi/bar/SysTrayItem.qml:25,120`: `reading` now comes from `sampler.reading`. There is no behaviour change; `test_tray_icon_tint.sh` passes untouched.

### `4e4d8e166`: the new default

- `modules/common/Config.qml:629-630`:
  - `invertPinnedItems: false`. An app is in the list unless it is pinned.
  - `pinnedItems: ["Fcitx"]`. The input method shows a state, not an app.
  - Comments now say what each key means. No new key.
- `services/TrayService.qml:20-23`: `titleForItem(item)` returns the tooltip title, else the title, else the id. `getTooltipForItem` (`:25-30`) now calls it.
  - Why: the row's name is exactly the tooltip's title, and the raw id appears only when the app gives nothing else.
  - The change is behaviour-neutral: same output, so waffle's tooltips are unchanged.
- `tests/test_config_merge.sh:158-173` (section 5): a case for the default change. Results are under "What an existing user gets".

### `8e5a6d395`: the button and the list

#### `modules/koompi/bar/SysTray.qml` (198 lines at HEAD, rewritten)

Line numbers are at HEAD.

- `:24-25` `hasList` and `attention`, read from `TrayService.unpinnedItems`.
- `:27` `gap`: 15 horizontal, 8 vertical, the base's `columnSpacing`/`rowSpacing`.
- `:29-38, 51-64` `slots`, `syncSlots()` and `dropSlot()`.
  - A pinned app gets a slot.
  - An app that is unpinned keeps its slot until it has shrunk to nothing, so there is no jump.
  - An app that quits loses its slot at once, because the slots follow `SystemTray.items` as well as the pins (`2be4a52df`).
- `:40-49` each slot carries the gap after it. With no button, the last gap is trimmed by the same progress, so the right end never jumps when the button goes.
- `:66-95` `toggleList`, `closeList`, `closeAll` and `showMenu`. These keep one menu open at a time, whether it opened from an icon or from a row.
- `:97-102` one `HyprlandFocusGrab` over the list, the bar and the open app menu. A click outside clears it and closes everything.
  - This is the fix for the old overflow; see "Why the old overflow was called broken".
- `:118-153` the slot delegate. One `slotShown` on `Appearance.animation.elementMove` drives the slot's room and the icon's opacity together.
  - Each slot drops itself through its own `Qt.callLater` closure (`2be4a52df`, see below).
- `:155-178` the button's slot. `shown` is also on `elementMove`, so the button grows in and shrinks away.
- `:180-197` a plain `Loader` for the list, active while it is open, as `GlobalMenu` does.

#### `modules/koompi/bar/SysTrayButton.qml` (48 lines, new)

- It is a `BarPanelButton`, the same component as the bell and the sliders glyph, so it shares their size, hover, ripple and scheme.
- `:14` tooltip `Translation.tr("Background apps")`, hidden while the list is open.
- `:20-29` the chevron, at `pixelSize.larger` in `colText`: `expand_more` on a top bar, `expand_less` on a bottom bar, `chevron_right` or `chevron_left` on a vertical bar.
- `:31-46` the attention dot, 7 px. It is the size of the bell's unread dot, drawn in `barScheme.fg` with a `worstCase` ring.

#### `modules/koompi/bar/SysTrayList.qml` (286 lines, new)

- `:33-48` the scheme and surface. It takes `barScheme` and `barGlass` through the bar's window, with the tint raised for the wallpaper bands under the list through `BarTone.under`.
  - This is `GlobalMenuPopup`'s method. Its solid fallback is the bar's `barSurface`.
  - It adds no `Behavior` on any colour.
- `:50-83` placement. The list sits under the button with its right edge on the button's right edge, clamped to the screen. On a vertical bar it sits beside the bar.
- `:84-88` layer `quickshell:barMenu`, `Overlay`, keyboard focus `OnDemand` while open, as the bar's other menus do.
- `:95-102` `syncRows`: the rows trail the apps by a turn, so no row is destroyed under the click that removed its app.
- `:104-168` `trigger`, `pin`, `openMenu`, `closeMenu`, `moveHighlight` and `handleKey`: the arrows, Enter and Esc.
- `:170-181` one `shown` value on `animationDuration.snap` with `OutCubic`, the bar menus' role and curve. It drives the rows' opacity (`:259`) and the scale from 0.975 to 1 (`:248`, with no scale under Reduce Motion).
  - The glass itself is there at once: Hyprland blurs no pixel under 0.2 alpha.
- `:194-219` the app's own menu: the existing `SysTrayMenu`, anchored beside its row.
- `:221-285` the glass:
  - `Appearance.rounding.small`, with square corners on the edge shared with the bar.
  - the border colour of `GlobalMenuPopup`
  - inner padding 4, the bar menus' padding
  - a 200 px minimum width, so one short name still reads as a list

#### `modules/koompi/bar/SysTrayListRow.qml` (165 lines at HEAD, new)

Line numbers are at HEAD.

- `:23` the name, `TrayService.titleForItem`.
- `:30` rows are 36 px tall, the tray menu's row height.
- `:33-38` the highlight is `scheme.elementActive`. It shows on hover or under the keyboard.
- `:47-57` a left click acts; a right click opens the app's menu.
- `:68-102` the icon, at 20 px like the bar's tray icon:
  - It is hidden until it has been read, so a glyph never flashes in a colour made for another panel.
  - A picture shows in its own colours.
  - A glyph is drawn in `scheme.fg` through `ColorOverlay`. See decision 4.
  - An icon that fails to load shows `extension`.
- `:104-111` the name: `scheme.fg`, elided at 220 px.
- `:113-135` the Pin button, then the menu button.
  - A row whose app has no menu keeps that button's room while any row has one, so the Pin buttons stand in one column.
- `:138-164` `RowButton`, built on `RippleButton`:
  - hover `scheme.target.hover`, ripple `scheme.pressed`, `rounding.full`
  - glyph colour `fg` when the row is selected, `subtext` otherwise
  - a `PopupToolTip`

### `2be4a52df`: an app that quits just leaves

The full-shell screenshots showed one `TypeError: Cannot read property 'icon' of null` (`SysTrayItem.qml:103` and `:124`) in every case, when the fixtures quit. A new test step reproduced it and showed two causes.

- **A stale slot.** `Qt.callLater` keeps one call per function and uses the last arguments.
  - When several unpinned slots reached zero on one frame, `Qt.callLater(root.dropSlot, item)` dropped only the last one.
  - The others stayed in `slots` at zero width, invisible and disabled, until their app quit. Then they read a dead item.
  - The test caught it: `quit: the pinned app left the bar: ["easyeffects","kdeconnect","Fcitx"]`.
- **Reads of a dead item.** An app that quits destroys its `SystemTrayItem` before the models drop it. The bar icon, a list row, the row's menu button and the app's menu all read the item for that one turn.

The fix:

- **`SysTray.qml`:**
  - Each slot drops through its own closure (`:128-132`).
  - `syncSlots` also runs when `SystemTray.items` changes (`:31-33`), and skips nulls (`:52`, `:61-64`).
- **Null-safe reads:**
  - `SysTrayItem.qml:69,80-81,103,124`
  - `SysTrayListRow.qml:23,77,84,130`
  - `SysTrayList.qml:202-203,276`
- **The test's new step 10:** with the list open and Steam pinned, it kills Steam's fixture and the Khmer app's fixture. It then asserts that Steam leaves the bar and the Khmer row leaves the open list. The QML-error check covers the rest.
- **Before the fix** (`/home/userx/.tmp/I-handoff/quit-before.log`, at `8e5a6d395` plus the new step):

  ```
  FAIL quit: the pinned app left the bar: ["easyeffects","kdeconnect","Fcitx"]
  PASS quit: the listed app left the open list: [...]
  PROBE DONE 1
    WARN scene: @modules/koompi/bar/SysTrayListRow.qml[129:-1]: TypeError: Cannot read property 'hasMenu' of null
    WARN scene: @services/TrayService.qml[21:-1]: TypeError: Cannot read property 'tooltipTitle' of null
    WARN scene: @modules/koompi/bar/SysTrayListRow.qml[83:-1]: TypeError: Cannot read property 'icon' of null
    WARN scene: @modules/koompi/bar/SysTrayListRow.qml[76:-1]: TypeError: Cannot read property 'icon' of null
    WARN scene: @modules/koompi/bar/SysTrayItem.qml[124:-1]: TypeError: Cannot read property 'icon' of null
    WARN scene: @modules/koompi/bar/SysTrayItem.qml[103:-1]: TypeError: Cannot read property 'icon' of null
  FAIL: the tray probe did not pass
  ```

- **After** (`/home/userx/.tmp/I-handoff/quit-after.log`): 49 PASS, `PROBE DONE 0`, no QML error, and exit 0.

  ```
  PASS quit: the pinned app left the bar: ["Fcitx"]
  PASS quit: the listed app left the open list: ["Easy Effects","KDE Connect","tray-icon tray app lab"]
  ok   tray: ... names 4.5:1 in four cases; an app that quits just leaves
  ```

Base's `SysTrayItem` read `root.item.icon` the same way, so the pinned-icon half of the error may predate this job. I did not prove that on base, because base has no list to drive the step.

#### `tests/test_tray_one_button.sh` (781 lines, new)

- The real `SysTray` runs in a fixture bar window:
  - under a Hyprland nested in headless KWin
  - on a private bus (`tests/private-bus.conf`)
  - with its own HOME and `XDG_RUNTIME_DIR`
  - with the ecosystem flags set
  - with an empty config
- Six python-gi StatusNotifierItems stand in for the founder's tray:
  - Fcitx
  - Easy Effects, with a menu
  - Steam
  - KDE Connect, menu-only, as a white glyph
  - a Khmer-named app
  - the lab, with nothing but its id, as a flat purple plate
- Keys are sent with `wtype` into the nested compositor.
- Everything is cleaned up in a `trap`.

### Why the old overflow was called broken

`git log -S expand_more` points to the history repo's `ff7f8ba29` (2026-07-23). That commit replaced the overflow with "shown inline on the bar". The overflow had three faults:

- It was a hover `StyledPopup`, with no keyboard focus.
- Its focus grab named a window held in a `LazyLoader`, which was usually null.
- As a result, a click outside could not close it, and the keys did nothing.

What I did:

- The list is a layer with `OnDemand` keyboard focus while open.
- The grab in `SysTray.qml:95-100` is active only once the list's window exists, and its window list is filtered of nulls.
- The test proves the result: a click outside, Esc, Enter and a click on a row each close the list.

## The test that fails without the change

The full logs are in `/home/userx/.tmp/I-handoff/`.

### On base `8577b8aa5`

The new test, with base's QML (`base-test.log` and `base-probe.log`), exit 1:

```
FAIL: SysTrayButton.qml is missing: the tray has no button and list
FAIL: SysTrayList.qml is missing: the tray has no button and list
FAIL: SysTrayListRow.qml is missing: the tray has no button and list
FAIL defaults: invertPinnedItems is off
PASS defaults: pinnedItems is Fcitx: ["Fcitx"]
  WARN scene: @tray_probe.qml[88:-1]: TypeError: Cannot call method 'map' of undefined
FAIL: the tray probe did not pass
FAIL: a QML error while the tray ran
FAIL: rows: a click on the Khmer app's row did not activate it: |
FAIL: keys: Down to Steam's row and Return did not activate it:|
FAIL: pin: config.json holds , not Fcitx and steam
FAIL: unpin: config.json holds , not Fcitx alone
FAIL: the list is not the quickshell:barMenu layer:
FAIL: rows: no grab of a row's icon
```

The merge test's section 5, against base's tree (`base-merge.log`), exit 1:

```
FAIL: the tray's defaults are not the switch off and Fcitx pinned: {"filterPassive":true,"ignoredItems":[],"invertPinnedItems":true,"monochromeIcons":true,"pinnedItems":["Fcitx"],"showItemId":false}
```

### On HEAD

At `8e5a6d395`, the probe (`run3.log`) gave 47 PASS and `PROBE DONE 0`. At `2be4a52df`, with the quit step, it gives 49 PASS (`quit-after.log`). The test ends:

```
ok   tray: the bar shows Fcitx and one button; the list names the five in their own colours; rows activate, open menus, pin and unpin; keys; attention dot; no button with nothing to list; motion on the bar's roles; names 4.5:1 in four cases; an app that quits just leaves
```

The lines that carry the acceptance:

```
PASS bar: Fcitx alone is on the bar: ["Fcitx"]
PASS list: the five in the tray's order: ["easyeffects","kdeconnect","khmer-app","steam","tray-icon tray app lab"]
PASS list: each by name, the id only when there is nothing else: ["Easy Effects","KDE Connect","កម្មវិធីសិក្សា","Steam","tray-icon tray app lab"]
PASS list: a picture in its own colours, a glyph in the list's ink: easyeffects=own kdeconnect=ink khmer-app=own steam=own tray-icon tray app lab=ink
PASS list: under the button, flush with the bar, at 860,40
PASS rows: a menu-only app's row opens its menu, beside the list
PASS rows: the menu button opens the app's own menu: ["push_pin","Pin","Open Easy Effects"]
PASS keys: Escape closes the app's menu and keeps the list
PASS keys: a second Escape closes the list
PASS rows: a click on a row closes the list
PASS keys: Return on a row acts and closes the list
PASS pin: tray.pinnedItems holds it: ["Fcitx","steam"]
PASS pin: it is on the bar and out of the list, which stays open
PASS unpin: tray.pinnedItems is Fcitx again
PASS attention: a dot on the button
PASS nothing to list: no button, and the open list closed
PASS the switch on: every app on the bar but Fcitx, which is in the list: [...]
PASS dark: every name 4.5:1 on the list, the worst 8.33:1
PASS dark flipped: every name 4.5:1 on the list, the worst 12.07:1
PASS light: every name 4.5:1 on the list, the worst 10.90:1
PASS light flipped: every name 4.5:1 on the list, the worst 9.01:1
PASS <each case>: the list is the bar's glass, e.g. #9908140e and the bar #9908140e
```

The shell side of the test also checks these through the fixtures' own logs:

- `steam Activate` and `khmer-app Activate`
- `config.json` holding `["Fcitx","steam"]`, then `["Fcitx"]`
- the `quickshell:barMenu` layer in `hyprctl layers` (nested)
- orange pixels in the grabbed row icon

## Motion

The contract's Motion rules are met:

- **Roles:** open and close use `animationDuration.snap`, 100 ms with `OutCubic`, the bar menus' role and curve. Under Reduce Motion it stays 100 ms, which is within the 100 ms limit for a fade, and there is no scale. Pin, unpin and the button's own appearance use `Appearance.animation.elementMove`, which is 200 ms and 0 under Reduce Motion.
- **One value each:** the list's rows and scale share one value, and each slot's room and icon share one value.
- **No Behavior on a scheme colour:** the source check in the test proves it.

### Proof one: the test

The test samples every frame with `FrameAnimation`, in the real component. Qt's animation clock steps one vsync per frame, so a slow frame, such as the list's window mapping, stretches wall time but not the animation. The test therefore counts frames in motion, multiplies by the median frame, and asserts the budget plus one frame, as `test_bar_tone_fade.sh` does.

The pin width is sampled from `implicitWidth`, because the layout applies `width` at polish time, a frame late.

```
PASS open: the glass is never under 0.2 alpha: 0.85 0.85 0.85 ... (15 frames)
PASS open: the rows are in within the snap step and a frame: 6 frames of 16 ms, 96 ms (wall clock 132 ms; frames at 12 58 110 126 143 159 174 190 206 222 238 255 271 286 303)
PASS open: scale and rows start and land on the same frames: 0.975/0.00 0.975/0.00 0.986/0.43 0.992/0.70 0.997/0.88 0.999/0.96 1.000/1.00 1.000/1.00 ...
PASS open, Reduce Motion: the glass is never under 0.2 alpha: 0.85 ... (17 frames)
PASS open, Reduce Motion: the rows are in within the snap step and a frame: 6 frames of 16 ms, 96 ms (wall clock 144 ms; ...)
PASS open, Reduce Motion: no scale
PASS pin: the app comes onto the bar on the move role, within it and a frame: 12 frames of 16 ms, 192 ms (wall clock 192 ms; ...)
PASS pin: its room and its icon are one value: 0.0/0.00 0.0/0.00 10.0/0.29 17.8/0.51 23.7/0.68 27.6/0.79 30.0/0.86 31.8/0.91 33.1/0.95 33.9/0.97 34.4/0.98 34.8/0.99 34.9/1.00 35.0/1.00 ...
PASS unpin, Reduce Motion: it leaves the bar with no move, gone by frame 1
```

The scale and the rows move from the same frame and land on the same frame. The room and the icon's opacity are a single value. Against the old code these checks fail: base has no list and no slot (`base-probe.log`, the TypeError above).

### Proof two: the frames

The frames come from `hyprshot.sh` on the scratch copy (`/home/userx/.tmp/I-handoff/shots.sh`):

- The six fixtures run on the nested session's private bus.
- The screen really came up at **1280x800**, the size asked for (`magick identify`), not 1280x720.
- Each case runs these steps: `shot:bar`, `ipc:trayShot openIn 400`, ten `shot:open-fN` 10 ms apart, highlight a row, `shot:list`, `ipc:trayShot pinIn 400 steam`, ten `shot:pin-fN`, `shot:pinned`, the attention signal, and `shot:attention`.

**Frame spacing.** grim takes 0.6 to 0.7 s per frame, measured from the files' timestamps:

| Case | f0 to f1 | f1 to f9, average |
|---|---|---|
| dark | 0.69 s | 0.70 s |
| light | 0.61 s | 0.60 s |
| light-flipped | 0.71 s | 0.67 s |

The open (100 ms) and the pin (200 ms) are each shorter than one frame interval, so the harness cannot sample them. The test carries the timing; the frames carry "no jump before, no leftover after". I compared every frame by pixel hash and read the distinct ones in full.

**Open:**

- **Start:** `open-f0` is pixel-identical to `bar` in all three cases. Nothing moved before the open.
- **Middle:** in the light case only, `open-f1` caught the fade, crop `/home/userx/.tmp/I-handoff/light-open-frames.png`.
  - The glass is already at full tint.
  - The rows are about half in: grey names and faded icons.
  - The button's toggled plate is between its colours. That is `RippleButton`'s own background ease.
- **End:** from `open-f2` (light) or `open-f1` (dark, light-flipped), every frame through `open-f9` is pixel-identical. No leftover motion.
  - The list hangs flush under the button, with square top corners.
  - `list` differs from `open-f9` only by the highlight on the Khmer row.

**Pin:**

- **Start:** `pin-f0` is identical to `list`.
- **End:** `pin-f1` through `pin-f9` and `pinned` are identical. No frame caught the 200 ms move.
  - Steam is on the bar, drawn grey by G's rule for a picture. It sits between Fcitx and the button.
  - The list has four rows.
  - The button and the open list stayed where they were. Fcitx moved left to make room, because the right end is anchored right. No jump.

**Logs:**

- `qs.qslog` has no TypeError, ReferenceError, binding loop, "Cannot assign", "is not a type" or missing module in the dark set.
- The light and light-flipped sets come from the run before `2be4a52df`. Each has one TypeError pair, at fixture teardown. That error is the bug the commit fixed.
- The dark-flipped full-shell set was lost: the power-off at 17:13 killed the rerun mid-case. The probe's screenshots cover that case; see below.

## The full suite

The command was:

```
heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 TRAY_SHOTS=/home/userx/.tmp/I-handoff/shots ./tests/run.sh
```

The full log is `/home/userx/.tmp/I-handoff/suite.log`. Its tail:

```
241 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh test_translation_keys.sh
```

The BACKLOG baseline is 237 passed, 2 skipped, 2 failed on `a47974515`; after E landed it was 242 passed, 2 skipped, 2 failed on `ca61171ad`. The tree now has more tests, including the new `test_tray_one_button.sh`. Each failure:

- **`test_audiod_no_socket.sh`:** in the BACKLOG baseline on dev too ("audiod does not build"). It is a toolchain error, not this job: `build.zig:11:7: error: no field named 'ReleaseSafe' in enum 'lang.Optimize'`.
- **`test_shell_services.sh`:** in the baseline too, with the same audiod build error.
- **`test_translation_keys.sh`:** expected, and new to this job. It fails until you add the two keys (decision 2):

  ```
  FAIL: 2 Translation.tr literal(s) have no key in en_US.json:
  "Background apps"
  "Menu"
  ```

Other results:

- The two flaky tests, `test_lazy_surfaces.sh` and `test_overview_tiling.sh`, passed this run.
- These all passed: `test_tray_one_button.sh`, `test_tray_icon_tint.sh`, `test_config_merge.sh`, `test_motion.sh`, `test_keyboard_focus_gated.sh`, `test_qml_layering.sh`, `test_private_bus.sh`, `test_nested_hyprland_quiet.sh` and `test_bar_tone_fade.sh`.

## Screenshots

There are two sets: the probe's own shots in all four cases, and the full shell in three cases.

### The probe's four cases

These are from the test run inside the suite: `/home/userx/.tmp/I-handoff/shots/{bar,list}-{dark,dark-flipped,light,light-flipped}.png` at 1280x800. They are crops of the probe's bar, not the whole shell. The crops are `crop-*.png`, `pair-dark.png` and `pair-light.png` in the same folder.

In every case:

- **Placement:** the list sits under the button, flush with the bar, with square top corners.
- **Pins and menus:** the Pin buttons stand in one column. The menu buttons appear on Easy Effects and KDE Connect only.
- **Icons:**
  - Easy Effects (navy plate, orange mark), the Khmer app (green plate, yellow square) and Steam (blue dot on white) keep their own colours.
  - KDE Connect's X and the lab's flat plate are drawn in the list's ink.
- **Names:**
  - The full lab id shows: "tray-icon tray app lab".
  - The Khmer name "កម្មវិធីសិក្សា" renders whole, with no clipping of its subscripts or vowel signs above, in both tones.
- **Highlight:** the Khmer row's highlight is visible on both glasses.

The measured worst name contrast, each the bar's glass colour:

| Case | Worst contrast |
|---|---|
| dark | 8.33:1 |
| dark flipped | 12.07:1 |
| light | 10.90:1 |
| light flipped | 9.01:1 |

### The full shell

These are in `/home/userx/.tmp/I-handoff/full/{dark,light,light-flipped}/`, with side-by-side crops of the open list in `/home/userx/.tmp/I-handoff/full-lists.png`.

- **The bar reads, left to right:** Fcitx's circle, the button, "us", Wi-Fi, the sliders glyph, the bell and the clock. The list hangs under the button.
- **Light over the colourful light wallpaper:** a light glass list with the same rows.
- **The "light-flipped" set was not flipped.** The colourful plasma wallpaper was not dark enough at the bar for the flip to save 0.2 of tint (`BarContent.qml` `glassChoice`), so the bar stayed light. The button addendum below uses flat near-white and near-black walls, which do flip.

These full-shell shots show the button before the redraw in the addendum, with the small chevron.

## The glyph and the tooltip

**The glyph is a chevron pointing where the list opens.** On the top bar that is `expand_more`. On a bottom bar it is `expand_less`, and on a vertical bar `chevron_right` or `chevron_left`. Why:

- It is the overflow convention people already know: Windows' "Show hidden icons" chevron, and the shell's own former overflow, which used `expand_more`.
- It does not look like an app. The founder's complaint was marks that look like apps but say nothing; a grid or a dots glyph next to the app icons would be one more such mark.
- It says "something opens here", and which way.
- It sits in the bar's scheme at the bell's size, as a `BarPanelButton`.

**The tooltip is "Background apps".** The job offered "Apps in the background"; I chose the shorter form. Why:

- It names what is inside, not the mechanism: no "tray", "SNI" or "hidden icons".
- It is two words instead of four, and the same phrase Windows and Android use for these apps.
- The tooltip hides while the list is open, because the list then hangs where the tooltip would.

## What an existing user gets

The merge in `dots/.local/share/koompi/libexec/update` (`cmd_merge_config`, `MERGE_JQ_PROGRAM`) works per leaf, in three steps:

1. A user value equal to the old default takes the new default.
2. Any other user value is kept.
3. An array counts as one leaf.

A migration under `sdata/migrations` cannot do better, because after the merge it cannot tell the founder's legacy pin list from a new user's own pins.

**A user who never touched the switch** has `invertPinnedItems: true`, which equals the old default.

- The merge turns the switch off.
- If their pin list is still `["Fcitx"]`, it stays `["Fcitx"]`. Their bar shows Fcitx and the button, and every other app is in the list.
- Proof: `test_config_merge.sh` section 5 runs the real merge on two real dumps of the tree's defaults and gets `[false,["Fcitx"]]`.

**A user who turned the switch off** keeps it off.

- Their pin list already named the apps on the bar, so it keeps meaning that.
- Before, base showed every app inline anyway; now the apps they did not pin move into the list.
- Proof: the same section, `jq '.tray.invertPinnedItems = false'` as the user's value, keeps `false`.

**A user who turned it on on purpose** cannot be told apart from one who never touched it, because on was the old default. They get it off. They can turn it back on in Settings.

**The founder, and any never-touched user who edited the pin list.** The founder has `invertPinnedItems: true` and `pinnedItems: ["Fcitx", "tray-icon tray app lab"]`.

- With today's merge:
  - The switch goes off.
  - The pin list differs from the old default, so it is kept as it stands.
  - Its meaning turns over: under the old switch it named the apps kept off the bar, and now it names the apps on it. The lab lands on the bar.
  - That breaks "the founder's five must end up in the list with no hand edit".
- The merge script is not in my files, so the fix is a patch for you (decision 1). With it, the founder gets `{"invertPinnedItems":false,"pinnedItems":["Fcitx"]}`, and all five are in the list.

## Decisions for the lead

### 1. Apply the linked-leaf merge rule

The patch is `/home/userx/.tmp/I-handoff/lead/merge-linked-leaves.patch`, for `dots/.local/share/koompi/libexec/update`.

- It adds a `linked` table (`tray.invertPinnedItems` → `tray.pinnedItems`) and a `follow` pass after `merge3`.
- When the merge moves the switch to its new default, the linked list takes its new default too, because the user's list was written for the switch's old meaning.
- In every other case the list is the user's.

Its tests, section 6 for `test_config_merge.sh`, are in `/home/userx/.tmp/I-handoff/lead/merge-linked-case.sh`:

| Case | Result |
|---|---|
| The founder | `{"invertPinnedItems":false,"pinnedItems":["Fcitx"]}` |
| Switch already off by hand, pins `["Fcitx","steam"]` | kept |
| `{}` | the new defaults |
| A later update that leaves the switch alone | the list is left alone |

Proof that the case fails without the patch and passes with it:

- `bash /home/userx/.tmp/I-handoff/lead/check.sh /home/userx/.tmp/I-handoff/lead/update` prints `ok`.
- `check.sh .../update.orig` fails:

  ```
  FAIL: a pin list written for the old switch was carried over: {"invertPinnedItems":false,"pinnedItems":["Fcitx","tray-icon tray app lab"]}
  ```

- `regress.sh` runs the whole existing `test_config_merge.sh` plus section 6 against the patched copy, through `heavy.sh`: exit 0.

**Alternative considered: a new key**, for example `tray.barItems`. It would keep everything inside my files, but it drops the pins of users who had turned the switch off, and it leaves two keys for one meaning. I did not take it.

### 2. Add the translation keys

`test_translation_keys.sh` fails until these keys exist in `translations/en_US.json`:

| String | Where | Status |
|---|---|---|
| `"Background apps"` | `SysTrayButton.qml:14` | new |
| `"Menu"` | `SysTrayListRow.qml:131` | new |
| `"Pin"` | `SysTrayListRow.qml:115` | reused; the key exists at `en_US.json:436` |

No string is orphaned. Base's `SysTray.qml` had no `Translation.tr` strings, and waffle still uses its own. There is no Khmer translation file in the tree.

### 3. The edit to `modules/settings/BarConfig.qml`, Tray section, line 159

The founder's file, so I did not edit it; lines 153-174 are the same in the worktree and the main checkout.

Old:

```qml
            text: Translation.tr('Make icons pinned by default')
```

New:

```qml
            text: Translation.tr('Pin new apps to the bar')
```

The binding, `buttonIcon: "keep"` and the "Tint icons" switch stay as they are. Why:

- The switch decides where an app that you have neither pinned nor unpinned goes.
- "Pin" is the word on the list's button, so the setting and the button now speak one language.
- If you apply it, add the key `"Pin new apps to the bar"`; `"Make icons pinned by default"` becomes orphaned in 14 translation files.

**A quirk that predates this job, flagged and not fixed:** flipping the switch turns the meaning of the pin list over. With the default `["Fcitx"]`, turning it on moves Fcitx into the list and every other app onto the bar. Making the toggle keep what is on screen would need `onCheckedChanged` to rewrite `pinnedItems` to the complement. That is a behaviour change in a file that is not mine.

### 4. A one-colour glyph in the list takes the list's ink

This departs from "no tint here".

- The job says icons in the list show in their own colours. Pictures do: Easy Effects, Steam and the Khmer app, with the test checking orange pixels in a grabbed row icon.
- A glyph does not. By G's rule a glyph is one flat colour on clear. KDE Connect's white mark vanished on the light glass, because it was drawn for a dark panel.
- So the list draws a glyph in `scheme.fg`, the names' colour, as G does on the bar. A glyph's one flat colour carries no identity of its own.
- By the same rule, the lab fixture's flat purple plate counts as a glyph and is drawn in ink.
- If the founder wants the lab's purple kept, G's rule needs a narrower definition of a glyph, for example "white or black only". That is G's file and G's test.

### 5. Waffle

Waffle's code path is unchanged: `TrayService` gives the same split for the same config. The default change does reach waffle, though:

- Its overflow (`TrayOverflowMenu.qml`, reading `TrayService.unpinnedItems`) now holds every app but Fcitx.
- Before, it held Fcitx alone and the waffle bar showed the rest.
- This matches Windows 11, where the overflow holds apps until they are pinned. Revert the default only if waffle should keep the old split.

There is no `test_waffle*` file in the tree. The tests covering this path are:

- `test_tray_icon_tint.sh`, on the shared `SysTrayItem` and `TrayService`
- `test_keyboard_focus_gated.sh`
- `test_qml_layering.sh`
- `test_motion.sh`

All are in the suite run below.

### 6. Edit `docs/manual/05-the-strip-along-the-top.md:45`

No job owns this file. Old:

```
- the tray icons of running programs, then agent usage while it has something to show
```

New:

```
- the programs running in the background: the ones you pinned as icons, the rest behind one arrow button that lists them by name, with a dot on it when one needs you; then agent usage while it has something to show
```

### 7. Opening the list from the keyboard

Not done. Once open, the list takes the keys. Opening it from the keyboard needs a bind or an IPC target in `Bar.qml` and `keybinds`, which are not my files. The bar's other menus take no keyboard binding either. If you want one, give `SysTray` an `IpcHandler { target: "tray"; function toggle() }`, the same shape as the hook I used in the scratch copy for the screenshots.

## The paragraph for `docs/navigation.md` (the bar's right end)

Add it after line 110 ("The bar's right end reads, left to right: ..."):

> The tray is the right end's first item: the apps pinned to the bar as their icons, tinted like the rest of the bar, then one button, a chevron pointing where its list opens, named "Background apps" in its tooltip. With nothing left to list there is no button. The list hangs from the button, cut from the bar's glass like the bar's other menus (a `quickshell:barMenu` layer, flush with the bar), one row per app that is not pinned: its icon in its own colours (a one-colour glyph in the list's ink, as on the bar), its name as the app gives it, Pin, and a menu button on the apps that have a menu. A click on a row does what a click on the app's icon does, activating it or opening its menu when the app has only a menu, and closes the list; right-click or the menu button opens the app's own menu beside the row. Up and Down move through the rows, Enter acts, Escape closes the app's menu and then the list, and a click anywhere else closes both. Pin moves the app onto the bar and Unpin, in the icon's menu, moves it back, each on the move role. `tray.pinnedItems` holds what is pinned, Fcitx alone by default because the input method shows a state rather than an app; `tray.invertPinnedItems` turns that over, putting every app on the bar except the listed ones. An app in the list asking for attention puts a dot on the button's corner.

## Deviations and notes

- **Light screenshots.** I did not seed a light `colors.json` with matugen, as N04 did. The scratch copy's test-only IPC hook (`trayShot light`) sets the light M3 palette directly on `Appearance.m3colors`. The values come from the probe, which sets the same light palette for its contrast cases. That was quicker in the nested session and drives the same `BarScheme` path. The scratch copy is `/home/userx/.tmp/I-handoff/scratch`; the hook is not in the worktree.
- **`test_motion.sh` ran once outside `heavy.sh`** during development. It is harmless: it runs a virtual KWin with `WAYLAND_DISPLAY` stripped. Every other nested run, and the suite, went through `heavy.sh`.
- **Strict mode.** `test_tray_one_button.sh` uses `set -euo pipefail`, as the contract says. Most of its siblings use `set -uo pipefail`, so it carries explicit guards where a failing pipe is expected.
- **Python.** The fixtures and `test_translation_keys` run `python3 -I`, the repo's convention for tests. The global preference is `uv`, but the tests follow the project.
- **A known limit.** If the bar's tone flips while the list is open, the list's glass tint snaps to the new tone rather than fading. `GlobalMenuPopup` does the same. Making it fade would put a `Behavior` on a scheme colour, which the Motion rules forbid.
- **Nothing of OpenAI's is involved.** No line in this job relates to OpenAI, ChatGPT or any model endpoint.

## Not done, and why

- **Opening the list from the keyboard:** see decision 7. It needs `Bar.qml` and the keybinds.
- **The linked-leaf merge rule, the BarConfig wording, the manual line, the `navigation.md` paragraph and the translation keys:** all are in files I do not own. Each is written above for you to apply.

## Addendum: the button's size and dot (`380ce55dd`)

The lead found two faults:

1. The chevron was about half the drawn size of its neighbours.
2. The chevron and its attention dot read as a check ("✓•").

**Measured drawn sizes**, by ink at a 55% threshold, at 1x:

| Glyph | Before (full shell, 1280x800) | After (full shell, 1920x1200, dark) | After (probe, all four bars) |
|---|---|---|---|
| Chevron | 9x5 | 13x7 | 13x7 |
| Bell | 13x15 | 13x15 | 13x15 |
| Sliders glyph | 13x13 | 13x13 | |
| Fcitx circle | 16x16 | 16x16 | |

**Why the font chevron could not just be enlarged.** I rendered Material Symbols Rounded at 960 px, one pixel per font unit (`/home/userx/.tmp/I-handoff/stroke.sh`):

- The bell is 640 units wide. `expand_more` is 446 units wide.
- Both draw an 80-unit line, which is 2 of 24 units.
- `expand_more` matches the bell's width only at 27 px, where its line is 2.3 px against the bell's 1.6 px.
- A lighter weight would load another instance of the variable font, about 8.5 MB (see `MaterialSymbol.qml`).

**The chevron** (`SysTrayButton.qml:14-56`):

- It is a `Shape`, drawn with `Shape.CurveRenderer` as `IslandShape` and `RoundCorner` are.
- Its width is `size * 2/3`, the bell's width. Its line is `size / 12`, the bell's line. `size` is `pixelSize.larger`.
- It has round caps and a round join, like the Rounded symbols.
- It is turned for a bottom bar (180) and a vertical bar (±90).
- Its box is the bell's box: an invisible empty `MaterialSymbol` at the same size gives the height, in the font instance the bell already holds.
- Its colour is still `colText`, with no `Behavior`.

**The dot** (`SysTrayButton.qml:62-77`) sits on the plate's top edge, straight above the right arm's tip: `horizontalCenterOffset: reach + stroke / 2`. Its look is unchanged: 7 px, `fg`, with the `worstCase` ring.

I chose that place by looking at an offscreen sketch of six candidates at 2x (`/home/userx/.tmp/I-handoff/sketch/d-zoom.png`; the source is `sketch.qml` in the same folder):

- **At the glyph's corner** (the old place): it is a check.
- **At the plate's 45° corner:** it reads as a badge, but it sits about 2 px from the arm's own 45° line, so a trace of the check remains.
- **At top centre:** it turns the chevron into a dotted down-arrow, which suggests "download".
- **Over the arm's tip** (chosen): it reads as a badge on the button's right, where the bell carries its dot.
  - Probe geometry: 4 to 5 px off the arm's line, about 4 px clear above the tip.
  - Full shell: about 4 px clear.

**Test.** `test_tray_one_button.sh` now checks two things:

- **The dot's place:** `attention: the dot sits on the plate, N px off the line of the chevron's arm`, which requires 3 px or more.
- **The chevron's width:** for each of the four bars it measures the chevron's ink width against the probe's bell and requires them within 1 px. It prints `ok bar-<case>.png: chevron drawn WxH, bell WxH`.

Runs, through `heavy.sh`:

- **The run with the first dot place** (dot left edge at the arm's end), `button.log` before this rerun: the width check passed in all four bars, with `chevron drawn 13x7, bell 13x15`.
  - The dot check failed: `3.0 px off the line`, at the 3 px edge, with a floating-point "inside" test.
  - I moved the dot over the tip and gave "inside" a 0.5 px tolerance.
- **The rerun with the committed code:** still queued at hand-off, behind the battery pause and the shared queue (pid 248938, writing `/home/userx/.tmp/I-handoff/button.log`). I have not seen its result.

**Crops, 2x, of the bar's right end beside the bell:**

- **Dark, real size 1920x1200, over a near-black wall:** `/home/userx/.tmp/I-handoff/btn-dark.png`. The top row has no dot; the bottom row has the dot. The bar surface file says `flipped: false`.
  - What I saw: the chevron is now as wide as the bell and as thin as the bell's line. The dot sits above its right tip, clear of the arm, and does not read as a check.
- **Dark-flipped, light and light-flipped,** over near-white and near-black walls: queued at hand-off (pid 252283, a hyprshot on `/home/userx/.tmp/I-handoff/scratch`, `shots-button.sh`, output in `/home/userx/.tmp/I-handoff/button/<case>/{bar,attention}.png`). I have not seen them.
  - For now the probe's four bars (`/home/userx/.tmp/I-handoff/shots2/bar-*.png`, 1280x800) show the new chevron in all four cases, beside a bell. They carry the earlier dot place.
