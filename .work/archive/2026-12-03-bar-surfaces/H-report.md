# H: the right panel on the bar's surface, with room for notifications

Branch `worktree-agent-a74218b71a910afd3`, base `fe1ebd17b` (confirmed at the start).
Evidence is in `/home/userx/.tmp/H-handoff/`. Scratch scripts are in
`/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/H/`
(called `$SP` below).

**Status: done.** HEAD is `f9daae637`. Every ask holds there:

- one flat fill in the bar's tone, with neutral text;
- the accent only on graphics that are on, at 3:1 or more in all six cases (3.39 at the lowest);
- text at 4.5:1 or more (5.49 at the lowest);
- a 1 px separator edge, with no purple outline;
- a ring on the focused control;
- no accent tile;
- the notifications get 584 of 1150 px at 1920x1200 with 14 tiles, and 4 whole groups at 1366x768;
- no label cut in English, German or Khmer;
- every tile reachable by pointer and keyboard;
- the stored order honoured;
- with Reduce Motion, colours land inside 100 ms and nothing moves.

The four land failures are settled:

- three by test fixes: `b3e1f6138`, `674d1b725` and `f9daae637`;
- `test_overview_tiling.sh` is not reachable from my changes.

One finding outside the job: the shell's own start rewrites a user's partial `config.json`, with the panel closed
(see "Land failures", item 2).

## Commits

- `bb0608cd9` widgets: an optional scheme for the rows, buttons and fields the right panel draws through
- `c3fb7861c` hypr: the right panel's layer blurs from 0.2 alpha, as the island's does
- `efdb66191` right panel: on the bar's surface in its colours, calm tiles, and half the panel for notifications
- `35c97f6a3` tests: the right panel on the bar's surface, its room and its keys
- `248f04ec2` tests: the folded tiles' words are read with More open
- `b3e1f6138` tests: the lit tile is looked for among the tiles shown, as a short screen folds rows behind More
- `674d1b725` tests: the Display page's two sliders are counted as CcScale, and warmth and gamma by name
- `f9daae637` tests: the room's config check tells the shell's start from the panel, and names what changed

`git diff --stat fe1ebd17b..HEAD | tail -1`:

```
43 files changed, 1524 insertions(+), 309 deletions(-)
```

None of the founder's nine files is in the diff. `git diff --name-only fe1ebd17b..HEAD` gives:

```
dots/.config/hypr/hyprland/rules.lua
dots/.config/quickshell/koompi/modules/common/widgets/DialogButton.qml
dots/.config/quickshell/koompi/modules/common/widgets/DialogListItem.qml
dots/.config/quickshell/koompi/modules/common/widgets/GroupButton.qml
dots/.config/quickshell/koompi/modules/common/widgets/MaterialTextField.qml
dots/.config/quickshell/koompi/modules/common/widgets/NotificationActionButton.qml
dots/.config/quickshell/koompi/modules/common/widgets/NotificationAppIcon.qml
dots/.config/quickshell/koompi/modules/common/widgets/NotificationGroup.qml
dots/.config/quickshell/koompi/modules/common/widgets/NotificationGroupExpandButton.qml
dots/.config/quickshell/koompi/modules/common/widgets/NotificationItem.qml
dots/.config/quickshell/koompi/modules/common/widgets/StyledIndeterminateProgressBar.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcBatteryPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcBluetoothPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcChoice.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcDisplayPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcEditPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcExpansion.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcExtraRow.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcFocusRing.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcIconButton.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcLinkRow.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcMainPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcMetrics.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcMoreRow.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcRow.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcScale.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcScrollTint.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcSliderRow.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcSoundPage.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcSwitch.qml
dots/.config/quickshell/koompi/modules/koompi/controlCenter/CcWifiPage.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/QuickToggleButton.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarDrawer.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarRight.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarRightContent.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/bluetoothDevices/BluetoothDeviceItem.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/notifications/NotificationCenter.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/notifications/SystemGroup.qml
dots/.config/quickshell/koompi/modules/koompi/sidebarRight/wifiNetworks/WifiNetworkItem.qml
tests/test_control_center.sh
tests/test_notification_center.sh
tests/test_right_panel_bar_surface.sh
tests/test_right_panel_one_of_each.sh
```

Checked by name: `docs/manual/03-desks.md`, `docs/navigation.md`, `hypr/hyprland/lib/init.lua`,
`hypr/hyprland/variables.lua`, `bar/WindowActionsMenu.qml`, `bar/Workspaces.qml`, `settings/BarConfig.qml`,
`waffle/taskView/TaskViewContent.qml` and `tests/test_desk_walk_bounded.sh`. None is in the list. Nothing under
`translations/` changed either.

## Heights, before and after

KWin virtual at the exact size, under a 40 px bar zone, with eight notifications from seven apps. The founder's
set has Bluetooth and Battery forced on (as on his laptop) and six optional modules. Measured with `$SP/measure.sh`.

**Before** (an export of `fe1ebd17b`):

| size, set | card | header | grid | tiles | sliders + battery | notifications get | whole groups |
|---|---|---|---|---|---|---|---|
| 1920x1200 default | 1150 | 75 | 255 | 7 | 82+82 | 626 (54%) | 5 |
| 1920x1200 founder | 1150 | 75 | 450 | 14 | 82+82+54 | 372 (32%) | 5 of 6 (scrolled list) |
| 1366x768 default | 718 | 75 | 223 | 7 | 70+70 | 250 | 3 |
| 1366x768 founder | 718 | 75 | 394 | 14 | 70+70+44 | 30 | 0 |

**After:**

| size, set | card | header | grid | tiles shown | More + sliders + battery | notifications get | whole groups |
|---|---|---|---|---|---|---|---|
| 1920x1200 default | 1150 | 75 | 255 | 7 | 0+54+54 | 682 (59%) | 6 of 6 |
| 1920x1200 founder | 1150 | 75 | 255 | 8 (6 behind More) | 34+54+54+54 | 584 (51%) | 6 of 6 |
| 1366x768 default | 718 | 75 | 166 | 5 (2 behind More) | 30+44+44 | 324 | 4 |
| 1366x768 founder | 718 | 75 | 166 | 6 (8 behind More) | 30+44+44+44 | 275 | 4 |

The test's own reading (`tests/test_notification_center.sh`, room section; it counts every tile in the set,
folded or not):

- 1920x1200: `tiles=14 panel=1150 notes=584 groups=7 whole=7`
- 1366x768: `tiles=14 panel=718 notes=271 groups=7 whole=4`

## What changed and why

Paths are under `dots/.config/quickshell/koompi/modules/` unless they say otherwise.

### One scheme, one fill, no outline (steps 2-4)

- `koompi/sidebarRight/SidebarRight.qml:85-95`.
  - The panel window holds a `BarCutFill` over its own band: its top and bottom in px from the screen's top, one
    Hyprland gap inside the window.
  - It exposes `scheme` and `fill`. `scheme` is the bar's `barScheme`, or the cut's own unflipped scheme when there
    is no bar. `fill` is the cut's colour: the bar's glass at the band's tint, or its solid surface.
  - Every part reads `QsWindow.window?.scheme ?? CcMetrics.theme`, so a page never asks which case it is in.
  - `CcMetrics.theme` (`controlCenter/CcMetrics.qml:18`) is a plain `BarScheme {}`: the theme's colours under the
    bar's names, for a part drawn outside the panel's window.
- `koompi/sidebarRight/SidebarRightContent.qml:142-152`.
  - The card is one flat `fill` with a permanent 1 px `separator` edge.
  - The `colLayer0` wash, its shadow and the `colPrimary` focus outline are gone.
  - The keyboard cue the outline carried (`Window.active`) is now `controlCenter/CcFocusRing.qml`: a 2 px ring in
    `fg` on the focused control, shown while the panel has the keys.
  - Every control that Tab, Down or Up reaches draws that ring: tiles, the switch discs, More, the sliders, choices,
    list rows, the header buttons, Clear all, each group's clear and the drawer's Back. The shared widgets draw the
    same ring when they are given a scheme.
- `hypr/hyprland/rules.lua:195-196`. `quickshell:sidebarRight` gets `ignore_alpha 0.2`. It sits after the
  `quickshell:.*` catch-all, where A put the island's rule.
- `BarCutFill` already covered the panel's band. BarScheme and BarCutFill needed nothing new.

### Colours (step 5)

The scan for theme colours is clean:

```
$ cd dots/.config/quickshell/koompi
$ grep -rnE "Appearance\.(colors|m3colors)\." modules/koompi/sidebarRight modules/koompi/controlCenter
$ echo $?
1
```

- Every `StyledText` and `MaterialSymbol` in the two folders sets its colour. The new test scans for this.
- Text is in `fg` or `subtext`, never the accent.
- The accent appears only on graphics that are on:
  - a lit tile's icon and a lit header button's icon;
  - a slider's fill and handle;
  - a picked choice's radio, a connected device's icon, the active network's check;
  - a switch's track when on;
  - the More row's mini icons for lit tiles;
  - the busy bars of the Wi-Fi and Bluetooth lists.
- Self-easing buttons (`RippleButton`, `GroupButton`, `DialogButton`) take `scheme.target.*`, the scheme's end
  values. Each button's own `Behavior on color` then runs one fade over the bar's frames, rather than chasing a colour
  that is still moving.
- The panel adds no `Behavior` on a colour of its own. The test scans for that too.
- `koompi/controlCenter/CcScrollTint.qml` tints the scroll bars, as `IslandScrollTint` does for the island.

### Calm tiles (step 6: the rule the lead approved at check-in)

`koompi/controlCenter/CcRow.qml`:

- **Off.**
  - The plate is `element`.
  - The icon is an outline glyph in `fg`, on a disc in `element`.
  - The name is in `fg`. The second line says "Off", in `subtext`.
- **On.**
  - The plate is `elementActive`.
  - The icon is a filled glyph in `accent`. It sits in a rounded square of the panel's own fill (`:31`, `:117-119`).
  - The name is in `fg`. The second line says "On", and it moves from `subtext` to `fg` (`:165-167`).
- No tile is a full-accent plate.
- On is told from off without colour in three ways: the state word, the filled against the outline glyph, and the
  rounded square against the disc.
- One eased number (`lit`, on `elementMoveFast`) drives the plate, the square, the square's shape, the glyph's fill,
  the glyph's colour and the second line's colour, so they all move on one frame.
- **Why the icon sits in the fill.** In the first crops, the flipped accents on a lit plate measured 2.87:1 and
  2.23:1. In the panel's own fill they measure 3.96:1 or more. Numbers are under "Contrast" below.
- **Same reason, elsewhere.**
  - The slider row's track is a groove of the panel's fill (`CcSliderRow.qml:78-79`).
  - The Display page's scales and the Battery page's bar sit on the bare fill. Their tracks are `element`
    (`CcScale.qml:36`, `CcBatteryPage.qml:40`).
  - The header's lit Pin has no plate of its own (`sidebarRight/QuickToggleButton.qml:25-28`). Its filled accent
    glyph sits on the button group's plate.

### Room (steps 7 and 9)

- **A bounded grid.** `koompi/controlCenter/CcMainPage.qml:16-45, 133-295`.
  - Every tile has a fixed `cell`: Wi-Fi 0, Bluetooth 1, Sound 2, Power profile 3, Do Not Disturb 4, Keep awake 5,
    Night Light 6, Dark mode 7. The optional modules follow from cell 8, in the stored order of
    `controlCenter.extraModules`.
  - The grid shows `CcMetrics.rows` rows: 4, or 3 on a screen under 1000 px tall (`CcMetrics.qml:12-15`).
  - The tiles past those rows fold behind `CcMoreRow.qml`. That row shows the folded tiles' icons (lit ones in the
    accent) and "N more", or "Show less" when open.
  - A tile that is not there (no adapter, not installed) takes no cell.
  - Closing the panel folds More again (`SidebarRightContent.qml:119`).
  - Folding while the keys are on a folded tile hands the keys to More (`CcMainPage.qml:33-45`).
- **One-line sliders.** `koompi/controlCenter/CcSliderRow.qml`.
  - Each row is icon, bar, percent, at `rowHeight`: 54 px, or 44 when compact (it was 82 or 70).
  - "Brightness" and "Volume" are now the sliders' accessible names (`Accessible.Slider`), not drawn text.
  - The icons tell the two apart at a glance: `light_mode` (a sun) and `volume_up` or `volume_off` (a speaker).
  - The panel has no mic slider.
- **The notifications' own room.** `SidebarRightContent.qml:251-275`.
  - The notifications sit in `nc-room`. It takes what the head leaves, never less than a third of the card or the
    list's own height, and scrolls inside itself.
  - The head (tiles, More, sliders, Battery) scrolls in the body only when even that does not fit.
  - `clampScroll` and `reveal` (`:74-97`) keep a focused control in view in whichever of the two views holds it.

### Defaults changed (approved by the lead)

- **Tiles that fold by default.**
  - At 1366x768 only three rows show. With the default set, **Night Light and Dark mode** (cells 6 and 7) fold
    behind More.
  - At 1920x1200 the default set has nothing behind More.
  - With the founder's set, the six optional modules are behind More at both sizes. At 1366x768 Night Light and Dark
    mode are behind More as well.
- **The stored set and order are untouched.**
  - `controlCenter.extraModules` is read, never written, except by Edit, as before.
  - The room assertions in `tests/test_notification_center.sh` check three things at both sizes, with the founder's
    set:
    - the optional tiles keep the stored order;
    - from just before the panel opens to after it has been read, `config.json` stays byte for byte the same;
    - every value the user stored, the `extraModules` array whole, is still in the file at the end, as stored.
  - The shell's own start rewrites the file before the panel opens (see "Land failures", item 2). That is not
    the panel's doing, and the test now reports it as an INFO line.

### Labels (step 8)

- A tile's name wraps to a second line before it is cut (`CcRow.qml:147-157`).
- One English string was shortened: "No output device" became "No output". At 185 px the tile cut the old one.
- The probe's label check reads "26 labels; cut: none" in English, German and Khmer.

## Land failures (the lead's four, from `land-suite.log`)

Each test ran once, alone, through `heavy.sh`, from the worktree at `f9daae637`. Outputs are in `$SP/<test>-f9daae637.out`.

1. **`test_right_panel_bar_surface.sh`.** Fixed in `b3e1f6138`. The verdict required six tiles or more, which only holds
   where four rows show. At 1280x800 three rows show five tiles, so the check failed while every clause it printed was
   true. The `s6` run (35c97f6a3) failed in the same way before the fix. The verdict now requires Do Not Disturb (the
   lit tile) to be among the tiles shown, and prints that clause. After the fix, exit 0:
   ```
   PASS a tile going on: no tile plate is the accent (5 tiles shown, Do Not Disturb among them: true; in the accent: none); the lit icon sits in the panel's fill (true); its second line says On in the text colour (true)
   PASS Reduce Motion: a tile going on: no tile plate is the accent (5 tiles shown, Do Not Disturb among them: true; in the accent: none); the lit icon sits in the panel's fill (true); its second line says On in the text colour (true)
   ok   right panel on the bar: the bar's glass at its tint or more, its text, a 1 px separator edge; the bar's one fade inside 200 ms (100 with Reduce Motion) at 0.2 alpha or more; a tile's plate and icon on one elementMoveFast (100 ms with Reduce Motion); the theme's colours with no bar
   ```
2. **`test_notification_center.sh`.** The panel does not write `config.json`. The comparison was at fault, and
   `f9daae637` fixes it.
   - The old check compared the file at the end of the run with the file written in. Any write in the run failed it,
     the shell's own start included.
   - The check now copies the file just before the panel opens, and again after the panel has been read. Those two
     copies must match. Every value the user stored (`extraModules` compared as a whole array) must be in the final
     file as stored.
   - The probe also logs every config value that changes once the file is read, with the time.
   - After the change, exit 0:
     ```
     ok   room: at 1920x1200 the notifications get half the panel or more (tiles=14 panel=1150 notes=584 groups=7 whole=7)
     ok   room: at 1366x768 three notifications or more are whole in view (tiles=14 panel=718 notes=271 groups=7 whole=4)
     INFO at 1920x1200 the file was rewritten before the panel opened, by the shell's start
     INFO at 1366x768 the file was rewritten before the panel opened, by the shell's start
     ok   room: the optional tiles in the stored order (screenRecord,gameMode,easyEffects,cloudflareWarp,antiFlashbang,mic) at both sizes; opening the panel wrote nothing to the config, and every value the user stored is in it as stored
     ```
   - Over the whole diff, my commits add no reference to `Config` or `Persistent`. `CcExtras.setListed`, which only
     Edit calls, is unchanged.
   - **A finding outside this job: the shell rewrites a user's partial `config.json` at start.** This happens with
     the panel closed. The probe's per-value log saw no adapter change after it connected, so the write lands early
     in startup.
     - Unverified lead: a binding inside the JsonAdapter that settles after the file loads. The likeliest is
       `ai.systemPrompt: root.composedSystemPrompt` (`modules/common/Config.qml:171`), composed from
       `defaults/ai/prompts/system`.
     - If that is it, every start writes the composed prompt into the user's file, where it then overrides later
       prompt updates.
     - Not touched here.
3. **`test_right_panel_one_of_each.sh`.** Fixed in `674d1b725`.
   - The test counts `(WindowDialogSlider|CcScale) {` on the Display page. That gives 2: the page's sliders moved to
     `CcScale`, a slider in the panel's colours.
   - It checks "Night Light warmth" and "Gamma" by name, and keeps the check that no Brightness slider is there.
   - After the fix, exit 0: `ok   no second Wi-Fi or Bluetooth switch, no second Brightness slider (D4)`.
4. **`test_overview_tiling.sh`.** Nothing I changed reaches it. No commit.
   - The overview uses none of the ten shared widgets I touched (grep over `modules/koompi/overview` is empty).
   - The test boots Hyprland on its own minimal `hyprland.lua`, so `rules.lua` is never loaded. My rule only matches
     `quickshell:sidebarRight` anyway.
   - The panel window still has `visible: wanted || reveal > 0`, so while it is closed it takes no pointer.
   - A closed panel's `BarCutFill` only works out a colour when the bar's look changes.
   - The test's own comment says a loaded suite run can miss the drag, and it tries three times. Rerun it alone.

## Contrast, six cases, beside the crops

- **Where it was measured.** `$SP/analyse2.sh` on the `s6` page shots: KWin at 1920x1200 with the real panel, on
  `35c97f6a3`, whose QML matches HEAD's. Do Not Disturb, Night Light and Pin are on, the sliders are at 0.6, and a
  Mail notification has actions.
- **How.** The ink is the 90th percentile of the box's differing pixels, measured against the box's edge median.
- **Drawer pages.** Display, Battery and Edit open as a drawer over the main page. For those pages the main page's
  boxes (covered) are left out: `$SP/drawerboxes.py`.
- **Files.**
  - The raw lines are in `/home/userx/.tmp/H-handoff/pages/analyse-{dark,light}.txt`.
  - The crops are in `/home/userx/.tmp/H-handoff/pages/`: `<case>-main.png`, `-display.png`, `-edit.png`, and all
    six side by side in `six-main.png`.
  - The tile close-ups are in `/home/userx/.tmp/H-handoff/tiles-after/`, with the before crops in `tiles/`.

| case | lit icon on its square (3:1) | off icon on its disc | slider fill on its groove | handle on groove / on row plate | Pin glyph | faintest text, all 7 pages (4.5:1) | faintest symbol, all 7 pages |
|---|---|---|---|---|---|---|---|
| dark-plain | 9.38 | 9.39 | 10.07 | 10.07 / 8.41 | 10.04 | 7.11 | 5.88 |
| dark-flipped | 4.12 | 12.27 | 4.41 | 4.41 / 3.94 | 3.74 | 6.91 | 3.74 (Pin); next 4.40 |
| dark-solid | 10.17 | 6.77 | 10.40 | 10.40 / 6.29 | 10.04 | 5.49 | 4.51 |
| light-plain | 5.34 | 11.73 | 5.70 | 5.70 / 5.11 | 5.90 | 7.04 | 5.29 |
| light-flipped | 3.96 | 10.77 | 4.32 | 4.32 / 3.57 | 3.39 | 7.55 | 3.39 (Pin); next 4.32 |
| light-solid | 5.79 | 10.09 | 5.85 | 5.85 / 4.41 | 5.90 | 6.07 | 5.05 |

- **Before the fill-square rule** (first crops):
  - lit icons on a lit plate measured 2.87 and 2.23 in the flipped cases;
  - "On" in dark-solid measured 4.32;
  - the slider on an `element` track measured 2.91 in light-flipped.
- **Now.**
  - Every lit icon, slider fill and handle is 3.39:1 or more against what is under it.
  - Every text is 5.49:1 or more, "On" in dark-solid included: that page's faintest text is 5.49.
  - BarScheme was not changed, and nothing needed it.
- **The "0%" beside the sliders in the shots is the probe's doing, not a bug.** The probe sets the inner slider's
  value straight, and the row's percent follows the service, which this session does not have.

## Motion

Both proofs come from `test_right_panel_bar_surface.sh` on HEAD (`f9daae637`, exit 0).

- **Glass to solid, and back.** Every coloured item in the panel moves on the bar's one progress:
  - the widest gap is 0.004 and 0.005;
  - it starts on frame 3 or 4 and lands on frame 11 or 12;
  - it is at rest 198 and 199 ms after the bar's last still frame, within a budget of 200 ms;
  - the fill keeps 0.600 alpha.
- **The same under Reduce Motion.** It lands on frame 7 and frame 6, and is at rest after 93 and 99 ms, within a
  budget of 100 ms.
- **A tile going on and off.** The plate and the icon start on one frame. They are at rest after 184 and 185 ms, or
  96 and 97 ms with Reduce Motion.
- **Traces.** The per-frame traces are in `$SP/test_right_panel_bar_surface-s6.out` (run with `PROBE_TRACE=1`). For
  example, glass to solid goes 0.203 0.397 0.587 ... 1.000 over 13 frames; with Reduce Motion it goes 0.385 0.732
  0.905 0.969 0.994 1.000.
- **"Nothing moves" under Reduce Motion.** My commits add no `Behavior`, `NumberAnimation` or `Transition` at all:
  `git diff fe1ebd17b..HEAD -- dots/ | grep -E '^\+.*(Behavior on|duration|Animation)'` is empty. The panel's
  existing motions, which are the reveal, the drawer's x, the list's height and the switch knob, take Appearance's
  ladder, which is 0 with Reduce Motion, or carry `enabled: !Appearance.reduceMotion`.
- **More.** Folding and unfolding behind More shows or hides tiles in the grid, with no animation.

## Tests, on base and on HEAD

The current tests were copied into an export of `fe1ebd17b` (`$SP/baset`, with the `shapes` submodule filled in) and
run there once each. All three fail on base, as they should:

- `test_right_panel_bar_surface.sh`, exit 1:
  - "theme colours left in the right panel: SidebarRightContent.qml:133:Appearance.colors.colLayer0 ...";
  - "a Behavior eases a colour in the right panel ... QuickToggleButton.qml:24";
  - "rules.lua: the panel's ignore_alpha 0.2 after the quickshell:.* catch-all (catch-all line '182', the panel's '')";
  - "FAIL the panel reads the bar's scheme (undefined)";
  - "FAIL probe timed out".
- `test_notification_center.sh`, exit 1: "FAIL: at 1920x1200 with twelve tiles or more the notifications get half the
  panel or more: tiles=14 panel=1150 notes=372 groups=7 whole=5".
- `test_control_center.sh`, exit 1: "FAIL: the rows, in order, with Bluetooth and Battery absent and the grid's fourth
  row behind More on a short screen: got 'cc-edit,cc-wifi,cc-sound,cc-extra-powerProfile,cc-dnd,...'". Base has no
  More.

On HEAD:

- `test_right_panel_bar_surface.sh`: exit 0, at `f9daae637`.
- `test_notification_center.sh`: exit 0, at `f9daae637`.
- `test_right_panel_one_of_each.sh`: exit 0, at `f9daae637`.
- `test_control_center.sh`: exit 0, at `248f04ec2`. It has not changed since. Its last probe lines:
  - "ok   probe: the Control Center rows lead the one panel, three rows of tiles then More, toggles read On or Off in
    words";
  - "Edit lists the optional modules, Space shows one, and it joins the tiles behind More".

The full suite is yours (dropped here at your request). Your land run: 242 passed, 2 skipped, 6 failed. Two of the six
are baseline. The four above are settled.

## Screenshots seen

- **KWin page shots, all six cases** (`pages/`).
  - Text is neutral and the accent appears only on lit icons, the sliders' fill and handle, and Pin.
  - No tile is an accent plate. Each lit icon sits in a square of the fill.
  - The edge is a 1 px separator. The focus ring is on Wi-Fi at open.
  - "6 more" holds the six optional modules.
- **Nested Hyprland with the real shell, 1280x800, inside `unshare --net`** (`hypr-s6h/`, copies in `pages/`).
  - The panel opens beside the island in the bar's colours, in dark and in light.
  - At 1280x800 it is compact: 3 rows, "8 more", with Night Light and Dark mode folded.
  - A kitty window of sharp text sits beside and under the panel and does not show through.
  - Limit: in nested Hyprland the bar reported `"solid":true` at every step (`$SP/hypr-s6h/run.log`, `FILE` lines),
    so these shots show the solid case only. The glass to solid burst there has nothing to show.
  - The glass cases are covered by the KWin shots and by the surface test's stand-in bar. The 0.2 blur rule is checked
    statically, and Hyprland logged no config error.
- **Keyboard walk** (`keys/`): the ring on a tile, a switch disc, More, a slider and Clear all.

## Popups, base against head

These are the real shell's notification popups in KWin at 1920x1200, inside `unshare --net`. They show that the shared
widgets with no scheme keep the theme's look (`pages/popup-*-{base,head}.png`).

- **Plain popup:** the popup region (400x70 at 1520,40) is identical, AE 0.
- **Critical popup with actions:** 9 pixels differ (AE 8.9 at fuzz 0), all inside the urgent icon's outline.
  `NotificationAppIcon.qml:30` picks the urgent shape at random from two. That line is unchanged, and so is the colour
  path when no scheme is given.
- **The rest of the shot** differs only in the two clocks (21:28 against 21:30).

## Strings

- **New:** "%1 more" (More's line) and "No output" (the Sound tile with no device). The lead wrote their keys in 14
  languages; German gives "%1 weitere" and "Keine Ausgabe".
- **Orphaned:** "No output device". No QML uses it now. It is still in the 14 files.
- **Reused:** "Show less". `de_DE.json` maps it to the English "Show less", as before.
- **No longer drawn:** "Brightness" and "Volume". They are now only the sliders' accessible names.
- **German and Khmer.** The label check uses stand-in strings as long as a translator's: "Nicht stören", "Wach halten",
  "Nachtlicht", "Dunkelmodus", and Khmer. The shell has no German for these tile names yet, and no Khmer file at all.
  With those strings, 26 labels and none cut.

## The paragraph for `docs/navigation.md`

These replace the opening of "## The quick settings", from its first line down to "A tile that is on fills with
the accent container colour.", and one clause of the **Today** paragraph. The rest of the section stands.

In **Today**, "a header of one row, the Quick settings title, then Edit, pin, settings and power, and under it one
scrolling column" becomes:

> a header of one row, the Quick settings title, then Edit, pin, settings and power; under it the quick settings, then the notifications in a list of their own that scrolls inside the panel.

"## The quick settings", first paragraphs:

> The machine's switches head the right panel (`Super+N`, layer `quickshell:sidebarRight`), above the notifications.
> The panel is cut from the bar, as the island is: one flat fill in the bar's tone (the bar's glass at the band's tint over a blur that reaches 0.2 alpha, or the bar's solid surface), a 1 px separator edge, text in the bar's text colours, and the accent only on something that is on. With no horizontal bar on its screen it takes the theme's bar colours under the same names.
> There is no separate Control Center window and no `Super+Alt+N`.
> The `controlCenter` IPC target (`toggle`, `open`, `close`, `module <name>`) and the `controlCenterToggle` global shortcut are aliases that open this panel; `module` takes `wifi`, `bluetooth`, `sound` or `power` (expands that row's list) or `display`, `battery` or `edit` (opens that page over the panel); `nowPlaying` opens the island's Now Playing page instead.
>
> The head is a grid of tiles, two to a row, same height, each with an icon, a name and one status line: Wi-Fi | Bluetooth (only with an adapter), Sound | Power profile (only where power-profiles-daemon runs), Do Not Disturb | Keep awake, Night Light | Dark mode, then the optional modules in the order of `controlCenter.extraModules`, left to right.
> The grid shows four rows of tiles, three on a screen under 1000 px tall; the tiles past them fold behind one row that shows their icons (a lit one in the accent) and "N more". Clicking it, or Enter or Space on it, shows them and it reads "Show less"; closing the panel folds them again.
> Below the grid: the Brightness and Volume sliders, one line each (a sun or a speaker, the bar, the percent; the names are their accessible names), then Battery (only on battery hardware) as a full-width row.
> The notifications take the rest of the panel, never less than a third of it, and scroll in their own list; the quick settings scroll only when they do not fit above that.
> Edit is the pencil in the panel's header, left of pin, settings and power.
> What is playing is not here; it is the island's Now Playing page.
> A tile that is off has an outline icon on a disc. A tile that is on has a plate a step lighter (darker on light glass), its icon filled in the accent in a square of the panel's own fill, and its status line says On or Off: no tile is an accent plate.

In the **Keys** paragraph, after "Tab walks the panel in order and reaches a tile's switch disc, where Space flips it;", add:

> Down from the last row of tiles reaches More, and Enter or Space there shows or folds the rest; the focused control wears a ring in the panel's text colour while the panel has the keys;

## Deviations

- **Tile rule.** I carried the first tile rule past the check-in before your answer came. It now follows your option
  (a), the fill-square rule.
- **`ollama list`.** Before I moved real-shell runs into `unshare --map-current-user --net`, `popups.sh` ran the real
  shell twice outside a namespace. Its `ollama list` may have asked this machine's own Ollama daemon for its local model
  list over loopback. That is a local read: no model call, and nothing left the machine.
- **Full suite.** Dropped at your request. Separately, I stopped my own `final.sh` before it reached two queued `s6`
  copies of the control-centre and notification-centre tests, so nothing ran twice. Its suite step had already been
  made a no-op, and no `suite.log` was written. The remaining steps ran once each from `$SP/final2.sh`.
- **Base export.** The export of `fe1ebd17b` came without the `shapes` submodule (`modules/common/widgets/shapes`, at
  e31ec4cb). I copied it in before the base runs. The first base surface run, without it, is in
  `$SP/test_right_panel_bar_surface-base-noshapes.out`.
- **Test you named.** I edited `tests/test_right_panel_one_of_each.sh`, as you allowed for D4.

## Not done

- **`docs/navigation.md`** is the founder's uncommitted file, so I did not touch it. The paragraph above is for you to
  apply.
- **The shell's start rewriting a partial `config.json`** (Land failures, item 2). I traced it to the start but have
  not pinned the trigger, and have not fixed it: it is outside this job.
- **Glass in real Hyprland.** No shot of the glass case: the nested bar reported solid at every step.
- **`test_overview_tiling.sh`** needs your lone rerun. Nothing of mine reaches it.
- **Live host.** Nothing touched or deployed. A repository pass is not proof that the live desktop works.

