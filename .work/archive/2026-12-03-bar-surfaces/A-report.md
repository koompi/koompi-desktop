# A. The bar's surface, shared and fading: report

Worker for job A. Worktree branch `worktree-agent-aa0e77d07c6cbff1d`, base `2ee4d025e`.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `hypr/`, `tests/` or `docs/`.

## Differences from "What others read"

None of the names differ. There are two additions and one widened signature:

- `unregister(screenName, bar)` takes an optional second argument, the bar window. Called with one argument it behaves exactly as the spec says. With the bar passed, a bar that was already replaced on its screen does not remove its successor. `Bar.qml` passes it.
- The bar window also has `barSurfaceTarget`, where the surface is going, as step 3 allowed.
- The scheme also exposes `target`, which is where it is going: the theme set, or the other tone's set with `textOnAccent`/`textOnError`. It also exposes `tone`, `surface`, `surfaceTarget` and `animated`.

## Commits

```
6077c331f hypr: the island and Kiri's dictation pill cut from the bar's glass
c96f7cc56 bar: one fade for every colour and the surface; accent and error pairs
d2f47b453 bar: its surface reachable per screen, and described for Kiri
57992480f docs: the bar's colours, for surfaces that touch it
```

`git diff --stat 2ee4d025e..HEAD | tail -1`:
```
 16 files changed, 1012 insertions(+), 67 deletions(-)
```

`git diff --name-only 2ee4d025e..HEAD`:
```
docs/agents/theming.md
dots/.config/hypr/hyprland/rules.lua
dots/.config/quickshell/koompi/modules/koompi/bar/ActiveWindow.qml
dots/.config/quickshell/koompi/modules/koompi/bar/AssistantButton.qml
dots/.config/quickshell/koompi/modules/koompi/bar/Bar.qml
dots/.config/quickshell/koompi/modules/koompi/bar/BarContent.qml
dots/.config/quickshell/koompi/modules/koompi/bar/BarPanelButton.qml
dots/.config/quickshell/koompi/modules/koompi/bar/BarScheme.qml
dots/.config/quickshell/koompi/modules/koompi/bar/GlobalMenu.qml
dots/.config/quickshell/koompi/modules/koompi/bar/GlobalMenuEntry.qml
dots/.config/quickshell/koompi/modules/koompi/bar/Pomodoro.qml
dots/.config/quickshell/koompi/modules/koompi/bar/UpdateBadge.qml
dots/.config/quickshell/koompi/services/BarSurface.qml
tests/test_bar_contrast.sh
tests/test_bar_surface.sh
tests/test_bar_tone_fade.sh
```

None of the founder's nine files is in the list. Job G's two files (`SysTrayItem.qml`, `services/Battery.qml`) are not in it either. The worktree is clean.

## What changed and why (file:line at HEAD)

### `modules/koompi/bar/BarScheme.qml` (184 lines)

- **:17–20** keep `flipped` as the target. They add `animated` (false by default, so the probes and a widget's own fallback scheme never animate) and `surfaceTarget`.
- **:39–44** add the theme's accent and error tokens: `colPrimary`, `colOnPrimary`, `colPrimaryHover`, `colPrimaryActive`, `colError` and `colOnError`.
- **:59–64** build the other tone's accent and error:
  - `legible()` (:148) steps the theme colour toward `ink` in twentieths until it holds 4.5:1 on `glass`, the way `tintOver` finds a tint.
  - `legibleOn()` (:157) picks `glass` or `ink` for the text on it.
  - Hover and active are mixed toward `ink`.
- **:66** `target` is the set the bar is going to.
- **:69–72** `tone` (0 is the theme set, 1 the other tone's) and `surface` are the drawn values on one progress.
- **:74–89** every token is `at(theme, other)` at `tone`.
- **:85, :89, :91–95** `onAccent` and `onError` are aliases to an inner object, because QML takes a binding on a property named `on<Upper>` for a signal handler.
- **:98–111** add one `_progress` and its NumberAnimation on `Appearance.animation.elementMoveFast`.
- **:112–129** handle a retarget (`flippedChanged` or `surfaceTargetChanged`). It snapshots the current drawn tone and surface as the start, so a second switch mid-fade turns from where the bar is.
- **:135–140** add `blend()` for the surface. A clear end takes the other end's colour, so the surface does not pass through black. The maths is inline because `ColorUtils.mix` goes through `Qt.color()`, which rounds both ends to 8 bits; through it the background jumped about 0.002 alpha on the first frame.
- **:175** `tintOver` reads `target.inactive`. With that, `lightText`, `glass`, `ink` and `tintOver` stay on the discrete `flipped`, and `BarContent`'s probes and `glassChoice` give their base answers. `test_bar_contrast.sh` and `test_bar_menu_glass.sh` pass unchanged in their assertions.

### `modules/koompi/bar/BarContent.qml`

- **:82–86**: the bar's own scheme sets `animated: true` and `surfaceTarget: root.surfaceColor`.
- **:88–90**: `surfaceColor` stays the target. It now tests `root.glassChoice` rather than `root.glass`. At base (line 87) a null `glassChoice` while `glass` was still true logged `TypeError: Cannot read property 'tint' of null`. That is visible in both base nested sessions and in base `test_bar_tone_fade`.
- **:108**: the background draws `root.scheme.surface`. Its `Behavior on color` is removed.
- **:158–159, :324–325**: the left-side RippleButton and the `colBackground` button feed RippleButton `scheme.target.*`. RippleButton (`modules/common/widgets/RippleButton.qml:140`, shared, not owned) has its own `Behavior on color`. Given the target, its single ease runs on the same role from the same frame, instead of lagging behind the scheme's fade.

### `modules/koompi/bar/Bar.qml`

- **:76** `barSurface` is `barContent.scheme.surface`, the drawn colour. **:77** `barSurfaceTarget` is `barContent.surfaceColor`.
- **:80** keeps `registeredScreen`, so a bar can leave the registry after its screen is gone.
- **:123–124** register on completion; **:128** unregisters on destruction.
- **:226, :245** the hug corners draw `barContent.scheme.surface`. Both `Behavior on color` are removed.

### Small files

- **`ActiveWindow.qml:122–128`**: the identity hover is the scheme's `hover` at an eased opacity, replacing a `Behavior on color` over a colour that is now already fading.
- **`AssistantButton.qml:29–30`, `BarPanelButton.qml:26–27`, `UpdateBadge.qml:35–36`**: `colBackgroundHover` is `barScheme.target.hover`. These are RippleButtons, for the reason given under BarContent.
- **`GlobalMenu.qml:10, :368–375`**: the title veil eases one number, `veil` (0 none, 1 hover, 2 open). Its colour mixes `element` and `elementActive` by it, and its opacity is `min(1, veil)`.
- **`GlobalMenuEntry.qml:6, :24–26, :62`**:
  - `light` is 1 under light text and 0 under dark, taken from `scheme.tone`. The selection colour and the rule colour are mixed by it, so they go with the fade.
  - The snap `Behavior on color` (old :47–52) is removed.
- **`Pomodoro.qml:4, :81–90`**: "running" eases a number, `lit`, and the colour is `mix(fg, inactive, lit)`.

### `services/BarSurface.qml` (new, 118 lines)

- **:21–38**: `bars`, `register`, `unregister`. The map is replaced on every change. When the last bar leaves, the file is withdrawn (:35–37). This covers a clean quit and a reload: a singleton's `Component.onDestruction` does not run at `Qt.quit`, but the bar delegates' destruction does, and so does `execDetached` from there. That was checked in a scratch experiment.
- **:41–47**: `focusedBar` is the bar for `Hyprland.focusedMonitor`. With no answer from Hyprland, as in a nested test session, it is the first screen's bar.
- **:49–78**:
  - `path` is `$XDG_RUNTIME_DIR/koompi-bar-surface.json`, and empty when there is no runtime dir, in which case nothing is written.
  - `description` is version 1 with the keys of design 3.4. It is built from `scheme.target` and `bar.barSurfaceTarget`, never from a fade frame.
  - `description` is empty when there is no bar, `bar.showBackground` is off, or the surface is clear.
- **:84–99**: `publish()` and `withdraw()`.
- **:101–107**: a 100 ms writer gives one write per burst.
- **:108–116**:
  - The writer is a FileView with `atomicWrites: true`, so the file is written whole and renamed into place.
  - Its path is empty while there is no file. FileView skips a write identical to the text it last wrote, even after the file was removed, and this resets that. Without it, the "background back" and "bar open again" cases failed.

### `hypr/hyprland/rules.lua:193–197`

These lines sit right after the `quickshell:barMenu` lines, with one comment line each:
- `quickshell:island` gets `ignore_alpha = 0.2`.
- `kiri-voice` gets `blur = true` and `ignore_alpha = 0.2`.

Nothing else in the file changed.

### `docs/agents/theming.md:45–93`

A new section, "The bar's colours, for surfaces that touch it", covers:
- the tokens and how the flipped accent and error are built;
- targets against what is drawn;
- that readers add no Behavior, and the RippleButton `target.<token>` exception;
- the `onAccent`/`onError` aliases;
- `BarSurface.bars[screen]` and what to read from the window;
- the runtime file's shape, when it is written and removed, and who reads it.

### Tests

- **`tests/test_bar_tone_fade.sh` (new)**:
  - Runs the real bar in KWin's virtual backend on a private bus with a private runtime dir.
  - Traces every coloured item and the scheme's `fg`, `subtext`, `element`, `accent` and the surface on every frame, from a FrameAnimation.
  - Covers flipped glass to solid, solid to flipped glass, both tone flips, and both Reduce Motion cases.
  - Asserts:
    - the same start and landing frame for everything (±1 frame for moves under 0.03);
    - one shared progress;
    - rest within 200 ms plus one frame (100 with Reduce Motion);
    - the surface and the hug corners' alpha at 0.2 or more on every frame;
    - no binding loop and no script error.
- **`tests/test_bar_surface.sh` (new)**:
  - Checks the three layer rules.
  - Starts two KWin virtual outputs on a private bus with Hyprland's state faked, and checks:
    - two bars in `bars` under their screens' names, each carrying what a reader takes;
    - a screen taken out of the bar's list and put back, and the bar closed and reopened;
    - the file in the private runtime dir with exactly the version 1 keys and types and the shell's pid;
    - flipped glass, glass and solid;
    - a new inode per switch, with no temporary left beside it;
    - one write per switch and none on the fade's frames;
    - Reduce Motion changing `fade_ms`;
    - showBackground off and on;
    - no bar, then the bar back;
    - no file anywhere after the shell quits;
    - no binding loop and no script error.
- **`tests/test_bar_contrast.sh`**: adds the accent and error pairs in the bar's own tone and flipped, in dark and light. `colOnPrimary`/`colOnError` are kept out of the "on the bar" token list, since they are drawn on the accent, not on the bar. Every existing assertion is intact.
- **`tests/test_bar_menu_glass.sh`**: unchanged, and it passes.

## What others read: exact names, copied from the code

- `BarSurface.bars[screenName]` (`services/BarSurface.qml:21`, `property var bars: ({})`) is the bar window or undefined. Calls: `BarSurface.register(screenName, bar)` and `BarSurface.unregister(screenName, bar)`, where `bar` is optional.
- On the bar window (`Bar.qml:72–78`):
  - `barScheme`: `readonly property BarScheme barScheme: barContent.scheme`
  - `barGlass`: `readonly property var barGlass: barContent.glassChoice`, which is `{flipped, tint}` or null
  - `barSurface`: `readonly property color barSurface: barContent.scheme.surface`, animated
  - `barSurfaceTarget`: `readonly property color barSurfaceTarget: barContent.surfaceColor`
  - `barWallpaper`: `readonly property string barWallpaper: barContent.wallpaper`
- On `barScheme`, these fade: `fg`, `subtext`, `inactive`, `element`, `elementActive`, `hover`, `pressed`, `group`, `separator`, `worstCase`, `accent`, `onAccent`, `accentHover`, `accentActive`, `error`, `onError` and `surface`.
- These are discrete, where the bar is going: `flipped`, `lightText`, `glass`, `ink`, `tintOver(columns, floor)` and `target`. The target sets name the on-colours `textOnAccent` and `textOnError`.
- `tone` is the progress, 0 to 1.
- The runtime file is `$XDG_RUNTIME_DIR/koompi-bar-surface.json` with keys `version`, `pid`, `solid`, `flipped`, `surface`, `alpha`, `ink`, `subtext`, `accent`, `on_accent`, `error`, `bar_height` and `fade_ms`. `version` is 1.

## The six `Behavior on color` files at base

| File | Colour from | Decision |
|---|---|---|
| `BarContent.qml` (background, base :105) | the surface | removed: draws `scheme.surface` |
| `Bar.qml` (hug corners, base :219, :241) | the surface | both removed: draw `scheme.surface` |
| `Pomodoro.qml` (base :86) | the scheme (`fg`/`inactive`) and its own "running" | moved: running eases `lit`, the colour mixes the fading scheme colours by it |
| `ActiveWindow.qml` (base :124) | the scheme's `hover` and its own hover | moved: the colour is the scheme's, the hover eases opacity |
| `GlobalMenu.qml` (base :373) | the scheme's `element`/`elementActive` and its own hover/open | moved: hover/open ease the number `veil` |
| `GlobalMenuEntry.qml` (base :48, a snap) | the selection colour, chosen by `lightText` | removed: mixed by the scheme's `tone`, so it goes with the fade |

`grep -rn 'Behavior on color' modules/koompi/bar` at HEAD finds nothing. In each widget, its own state still eases, as a number. RippleButton's own `Behavior on color` is in a shared file; the bar feeds it `scheme.target.*` (see BarContent above).

## The founder's two files

These were read at base and in the main checkout's working copy, and are identical in these respects.

- **`Workspaces.qml`**:
  - It reads `root.QsWindow.window?.barScheme ?? ownBarScheme` (line 19). Its own fallback `BarScheme {}` is unanimated by default.
  - Its colours are all scheme reads (`element`, `elementActive`, `fg`, `inactive` at 195, 219, 309–311, 326–328).
  - It has no `Behavior on color`; its Behaviors are on opacity, extent, radius and margins.
  - It needs no edit. In the shots, the pill now fades on the same frames as the bar, where at base it snapped on the first frame (figures below).
- **`WindowActionsMenu.qml`**: reads no colour at all. It needs no edit.

## Tests that fail without the change

The new tests and the extended contrast test were run on a base export (`2ee4d025e`) with the three test files copied in. The log is `/home/userx/.tmp/A-handoff/base-proofs.log`.

### At base

- **`test_bar_contrast.sh`** exits 1. There are no accent tokens:
  ```
  WARN scene: @contrast_probe.qml[13:-1]: TypeError: Cannot read property 'r' of undefined
  FAIL: a bar colour is under 4.5:1 on the worst wallpaper, or the probe did not finish
  ```
- **`test_bar_tone_fade.sh`** exits 1. Text lands on the first frame and the background later:
  ```
  FAIL flipped glass to solid: the scheme has fg, subtext, element and accent: missing scheme.accent
  FAIL flipped glass to solid: everything starts moving on frame 2; barSurface starts at frame 1; scheme.fg starts at frame 1; scheme.subtext starts at frame 1; scheme.element starts at frame 1; 2 CustomIcon starts at frame 1; 3 ColorOverlay starts at frame 1; ...
  FAIL flipped glass to solid: everything lands on frame 10; barSurface lands at frame 1; scheme.fg lands at frame 1; ...
  FAIL flipped glass to solid: one progress, the widest gap from the background's 1.000 (barSurface at frame 1 1.000 against 0.000)
  FAIL tone flip, flipped glass to own glass: at rest 244 ms after the switch, budget 200 ms and one frame (16 ms); 11 frames in motion
  FAIL tone flip, own glass to flipped glass: at rest 252 ms after the switch, ...
  (the same in all six cases)
  WARN scene: @modules/koompi/bar/BarContent.qml[87:-1]: TypeError: Value is null and could not be converted to an object
  FAIL: the bar does not switch as one
  FAIL: the bar logged a binding loop or a script error
  ```
- **`test_bar_surface.sh`** exits 1:
  ```
  FAIL: rules.lua: quickshell:island has no ignore_alpha = 0.2
  FAIL: rules.lua: kiri-voice is not blurred
  FAIL: rules.lua: kiri-voice has no ignore_alpha = 0.2
  FAIL probe timed out
  WARN scene: @surface_probe.qml[16:-1]: ReferenceError: BarSurface is not defined
  FAIL: the bar's surface is not shared as it should be
  ```

### At HEAD

The tone-fade and surface output is from `/home/userx/.tmp/A-handoff/run6.log`; the contrast output is from `contrast-head.log`. All exit 0.

- **`test_bar_tone_fade.sh`**: flipped glass to solid, solid to flipped glass, and both tone flips each pass with these figures:
  - 24 of 29 values move;
  - everything starts on frame 2 and lands on frame 10;
  - the widest gap from one progress is 0.005;
  - at rest in 207–208 ms (budget 200 ms plus one frame);
  - alpha 0.300 for the background and both corners.

  Both Reduce Motion cases: everything moves on frames 2 to 6, the gap is 0.006, and it is at rest in 111 ms (budget 100 plus one frame). Last line: `ok   tone fade: glass to solid, back, and a tone flip move every colour of the bar on one progress, inside 200 ms (100 with Reduce Motion), the surface at 0.2 alpha or more`.
- **`test_bar_surface.sh`**: every check passes, ending with:
  ```
  PASS the shell quit: no koompi-bar-surface file left anywhere
  ok   bar surface: two bars in the registry and out again; the runtime file's shape, pid, changes, atomic writes and removal; the layer rules
  ```
- **`test_bar_contrast.sh`**: the new pairs, with every old line unchanged:
  ```
  PASS dark own tone accent 11.01:1 on #08140e        PASS dark own tone onAccent on accent 7.73:1 on #cbc4cb
  PASS dark own tone error 11.08:1 on #08140e         PASS dark own tone onError on error 7.72:1 on #ffb4ab
  PASS dark flipped accent 4.76:1 on #f6f8fb          PASS dark flipped onAccent on accent 4.76:1 on #706e71
  PASS dark flipped error 4.76:1 on #f6f8fb           PASS dark flipped onError on error 4.76:1 on #8a6661
  PASS light own tone accent 6.08:1 on #f6f8fb        PASS light own tone onAccent on accent 6.47:1 on #645b6a
  PASS light own tone error 6.07:1 on #f6f8fb         PASS light own tone onError on error 6.46:1 on #ba1a1a
  PASS light flipped accent 4.51:1 on #08140e         PASS light flipped onAccent on accent 4.51:1 on #807a85
  PASS light flipped error 4.66:1 on #08140e          PASS light flipped onError on error 4.66:1 on #cb5c5b
  ok   contrast: every bar text colour reaches 4.5:1 in dark and light, solid and glass; the accent and error pairs in both tones
  ```

## Motion proofs

### 1. The test (frame-accurate, in-process)

See `test_bar_tone_fade.sh` above:
- **Base:** text, icons and `barSurface` change on frame 1, while the background eases on frames 2 to 10. The tone flips take 244 and 252 ms to come to rest.
- **HEAD:** every traced value starts on frame 2 and lands on frame 10 (frame 6 with Reduce Motion), on one progress.

### 2. Frames from `hyprshot.sh`, before and after

The base sessions used a scratch export of `2ee4d025e`; the after sessions used HEAD.
- **Output:** 1280x720. Hyprland 0.57 brings the nested output up at that size.
- **Setup:** dark mode, with a bright generated wallpaper so the glass flips. A floating kitty is moved against the bar (`hl.dsp.window.move({ x = 340, y = 12 })`) for glass to solid, and away (`y = 300`) for solid to glass.
- **Light:** the same, with the matugen light palette seeded and a dark wallpaper, which flips light glass the other way.
- **Spacing:** the times are when each shot step started, in ms after the move dispatch, from `run.log` T lines. Real spacing was 29–66 ms after and 64–100 ms before; the base sessions ran slower.
- **Samples:** the background at (470,6), the window title "Kitty" at (70,14), and the workspace pill at (676,8), green channel.

**Dark, glass to solid**

| frame | before: time, bg, text, pill | after: time, bg, text, pill |
|---|---|---|
| 0 | +10, 238, 282C2A, 212 | +4, 238, 282C2A, 212 |
| 1 | **+108, 221, E5E1E1 (light text on near-white), pill 27 (snapped)** | +47, unchanged |
| 2 | +197, 81, D6D3D3, 27 | +86, unchanged (window arriving under the bar) |
| 3 | +285, 53, D5D2D1, 27 | +133, unchanged |
| 4 | +356, landed (52, D5D2D1, 27) | **+176, 162, 8E8E8D, 76 (all part-way together)** |
| 5 | | +224, 82, C3C1C1, 31 |
| 6 | | +278, 57, D3CFCE, 27 |
| 7 | | +322, landed (52, D5D2D1, 27) |

**Dark, solid to glass**

- **Before:** frame 2 (+183) has the background at 156 with the text already dark (202422) and the pill already at 139 going to 212. It landed at frame 4 (+370).
- **After:** frames 0–3 are unchanged. Frame 4 (+205) has bg 191, text 747574 and pill 110; frame 5 (+257) has 232, 3A3E3C and 190; frame 6 (+302) has 237, 2B2E2D and 209. It landed at frame 7 (+368).

**Light, glass to solid**

- **Before:** frame 1 (+102) has the background still dark (47) with the text already dark (1D1C1E, dark on dark) and the pill snapped to 242. It landed by frame 3 (+294).
- **After:** frames 0–3 are unchanged. Frame 4 (+143) has bg 78, text 929494 and pill 154; frame 5 (+205) has 197, 3D3D3E and 238; frame 6 (+267) has 222, 303032 and 242. It landed at frame 7 (+305).

**Light, solid to glass**

- **Before:** frame 2 (+187) has the background mid (168) with the text already light (EBEEEC) and the workspace "2" invisible. It landed at frame 4 (+355).
- **After:** frames 0–3 are unchanged. Frame 4 (+171) has bg 165, text 505052 and pill 228; frame 5 (+237) has 44, C0C3C1 and 90; frame 6 (+302) has 33, D8DCDA and 56. It landed at frame 7 (+347).

**Reading:**
- **Before:** text, icons and the pill jump on the first moved frame while the background fades behind them.
- **After:** background, text, icons, the pill, the hug corners and the controls move on the same frames and land on the same frame.
- **Timing:** the window of motion is 4 to 6 sampled frames, consistent with the 200 ms role; the in-process test is the exact count.
  - The first moved frame in solid to glass is about the same before and after: +183/+187 before, +171/+205 after.
  - In glass to solid it is later after (+143/+176) than before (+102/+108). The strips show why: the kitty window comes under the bar at frame 2–3 in the after sessions and at frame 1 in the before ones, and the bar moves on the next frame each time.
  - The scheme retargets synchronously on `flippedChanged`/`surfaceTargetChanged` (`BarScheme.qml:112–113`), with no timer or `callLater`.

## Rest-state comparison (before against after, `magick compare -metric AE`)

| state | whole frame | bar strip (top 64 px) | both clocks masked |
|---|---|---|---|
| dark rest-flipped | 1868.96 | 280.771 | 0 |
| dark rest-glass | 1849.67 | 261.481 | 0 |
| dark rest-solid | 1784.5 | 260.17 | 0 |
| dark again-flipped (after the solid round trip) | 1790.22 | 265.89 | 0 |
| dark kitty-floating | 306.327 | | 0 |
| dark g2s-end / s2g-end | 724.454 / 980.656 | 223.503 / 265.89 | 0 / 0 |
| light rest-own | 1550.69 | | 0 |
| light rest-flipped | 1560.53 | | 0 |
| light rest-solid | 1538.77 | | 0 |
| light again-flipped / kitty-floating | 1663.8 / 322.09 | | 0 / 0 |
| light g2s-end / s2g-end | 630.519 / 941.957 | | 0 / 0 |

- **Where the differences are:** every one sits in two places, and both are the time.
  - The desktop clock widget (difference box 112x156+309+249): it showed 11:58 in the before sessions and 11:22–11:23 in the after ones.
  - The bar's right end, x 1079–1259 (regions 23x14+1079+13 "us", 26x23+1105+10 Wi-Fi, 36x36+1134+2 the sliders button, 20x23+1182+8 the bell, 42x18+1217+10 the clock).
- **The bar's right end:** the clock reads "11:58" against "11:22". The narrower text moves the right-aligned row by about a pixel.
  - Each icon region has the same mean before and after (59.28 against 59.32 for "us", 44.42 against 44.43 for the sliders button).
  - Shifting the after crop by +1 px drops the AE of x 1075–1205 from 155 to 56; the rest is sub-pixel anti-aliasing.
- **Everything else:** with the bar's clock end (1075,0 to 1279,44) and the desktop clock (300,240 to 430,415) masked, the AE is 0 in all 14 states, dark and light. The bar left of x 1075 is AE 0 in every state.
- **Round trip:** within the after sessions, again-flipped against rest-flipped (clocks masked) is AE 0 in dark and in light. Glass to solid and back returns the identical bar.

## The runtime file

From the dark nested session at HEAD (`shots-after/run.log`):

- **Flipped glass** (bright wallpaper, dark mode):
  ```json
  {"version":1,"pid":3117123,"solid":false,"flipped":true,"surface":"#f6f8fb","alpha":0.3,"ink":"#141816","subtext":"#414544","accent":"#706e71","on_accent":"#f6f8fb","error":"#8a6661","bar_height":40,"fade_ms":200}
  ```
- **Glass** (dark wallpaper):
  ```json
  {"version":1,"pid":3117123,"solid":false,"flipped":false,"surface":"#08140e","alpha":0.3,"ink":"#e6e1e1","subtext":"#c1bfbe","accent":"#cbc4cb","on_accent":"#322f34","error":"#ffb4ab","bar_height":40,"fade_ms":200}
  ```
- **Solid** (smart transparency off, and again with the kitty against the bar):
  ```json
  {"version":1,"pid":3117123,"solid":true,"flipped":false,"surface":"#08140e","alpha":0.85,"ink":"#e6e1e1","subtext":"#c1bfbe","accent":"#cbc4cb","on_accent":"#322f34","error":"#ffb4ab","bar_height":40,"fade_ms":200}
  ```

From the light session (after a shell reload, which withdrew the file and wrote it again under the new generation, pid 3119492):

- **Glass, own tone:**
  ```json
  {"version":1,"pid":3119492,"solid":false,"flipped":false,"surface":"#f6f8fb","alpha":0.3,"ink":"#1c1b1d","subtext":"#434244","accent":"#615c6b","on_accent":"#ffffff","error":"#ba1a1a","bar_height":40,"fade_ms":200}
  ```
- **Flipped glass:**
  ```json
  {"version":1,"pid":3119492,"solid":false,"flipped":true,"surface":"#08140e","alpha":0.3,"ink":"#f2f5f3","subtext":"#c3c8c5","accent":"#7e7b86","on_accent":"#08140e","error":"#cb5c5b","bar_height":40,"fade_ms":200}
  ```
- **Solid:**
  ```json
  {"version":1,"pid":3119492,"solid":true,"flipped":false,"surface":"#f6f8fb","alpha":0.9,"ink":"#1c1b1d","subtext":"#434244","accent":"#615c6b","on_accent":"#ffffff","error":"#ba1a1a","bar_height":40,"fade_ms":200}
  ```

In both base sessions, every `cat` of the file says "No such file or directory", as expected.

## Nested-session checks

- **`hyprctl configerrors`:** empty in all four sessions. Between `configerrors-begin` and `configerrors-end` there are only blank lines.
- **`qs log` of the after sessions:** no TypeError, ReferenceError, binding loop, "Cannot assign" or "is not a type". The only warnings are missing state files in the fresh HOME, polkit with no agent bus, and the island IpcHandler's signal notices.
- **Base sessions:** they log the `BarContent.qml[87]` null-`tint` TypeError, which HEAD fixes.
- **The one "error" in `hyprland-run.log`:** it is `[CCompositor::initManagers] Creating the Error Overlay!`, a debug line.

## Screenshots looked at, and what they showed

Each was read in full. All are 1280x720, under `/home/userx/.tmp/A-handoff/`.

**Dark, after (`shots-after/`)**

- `rest-glass`: a dark wallpaper; a dark glass bar with light text ("Desktop", workspaces 1 and 2, us, Wi-Fi, sliders, bell, 11:22); the desktop clock widget.
- `rest-flipped`: a bright wallpaper; a pale glass bar with dark text and a grey workspace pill.
- `rest-solid`: an opaque dark green-black bar with light text and the hug corners curving into the screen at both ends of its lower edge.
- `kitty-floating`: a pale flipped bar reading "Kitty / sh", the kitty window floating clear of it, and the bar unchanged.
- `again-flipped`: pixel-identical to `rest-flipped` outside the clocks.

**Light, after (`shots-light-after/`)**

- `rest-own`: a bright wallpaper; a pale glass bar with dark text; a lavender clock widget from the light palette.
- `rest-flipped`: a dark wallpaper; a dark glass bar with light text.
- `rest-solid`: an opaque light grey bar with dark text and hug corners over the dark wallpaper.
- `kitty-floating`: a dark flipped bar reading "Kitty / sh" with the window floating clear.
- `again-flipped`: identical to `rest-flipped` outside the clocks.

**Frame strips**

Each strip stacks the top 56 px of the pre-switch shot, frames 0–9 and the end shot (`analysis-dark/shots-{before,after}-{g2s,s2g}.png`, `analysis-light/shots-light-{before,after}-{g2s,s2g}.png`).

- **Before:**
  - The first moved row shows the bar text and icons almost invisible: light on a still-pale bar in dark, dark on a still-dark bar in light. The pill has already snapped to the end colour.
  - In s2g the mid-grey row has its text already at the end tone; in light the workspace "2" disappears.
- **After:**
  - Rows 3–4 show the kitty window arriving under an unchanged bar.
  - Row 5 has background, text, icons, the pill and the hug corners all part-way.
  - Row 6 is near the end, and row 7 onward is landed.
  - In the mid row the text is low-contrast against the mid-grey. That is inherent in any crossfade through the middle tone, and lasts one sampled frame.

**Base shots** (`shots-before/`, `shots-light-before/`): AE 0 against the after shots once both clocks are masked. The crops of the bar's right end (`analysis-dark/rest-glass-right-pair.png`) were read: 11:58 against 11:22, with the same icons.

No label text changed, so no Khmer check applies.

## Full suite (on 57992480f)

Run as `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`. The log is `/home/userx/.tmp/A-handoff/suite.log`.

```
239 passed, 2 skipped, 2 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh
exit 1
```

This matches the lead's baseline in BACKLOG.md (237 passed, 2 skipped, the same 2 failed on `a47974515`), plus the two new tests. Both failures are the audiod build: `build.zig:11:7: error: no field named 'ReleaseSafe' in enum 'lang.Optimize'`. The following all pass: every bar test, `test_motion`, `test_motion_hypr`, `test_file_length`, `test_island_day`, `test_private_bus` and `test_nested_hyprland_quiet`.

## Translation strings

None added, none orphaned. No user-visible string changed.

## OpenAI confirmed-or-guess lines

Not applicable: nothing of OpenAI's is touched.

## Paragraph for `docs/navigation.md`

After line 107 ("A solid bar gives its menus its solid colour..."):

> The bar's colours are one set that fades as one: glass to solid, back, and a tone flip move the background, the hug corners, the text, the icons and the controls on the same frames over the effects role (100 ms with Reduce Motion), where the background used to fade under text that had already jumped.
> A window that touches the bar and is cut from its surface finds that screen's bar in `BarSurface.bars` (`services/BarSurface.qml`) and reads its scheme, glass and surface as the bar's own menus do, including an accent and an error pair that hold 4.5:1 on either tone.
> Kiri's dictation pill, drawn outside the shell, reads the focused screen's bar from `$XDG_RUNTIME_DIR/koompi-bar-surface.json`; Hyprland blurs the island and the pill (`kiri-voice`) from the same glass cutoff as the bar.

## Not done, and follow-ups

- **RippleButton** (`modules/common/widgets/RippleButton.qml:140`, shared) keeps its own `Behavior on color`. It is not owned, so the bar feeds it target colours. A fade-aware RippleButton would remove the `target.<token>` exception documented in theming.md.
- **GlobalMenuPopup's glass tint** is built from the discrete `scheme.glass` and `tintOver`, so a menu open across a switch snaps its glass. A solid menu follows the fading `barSurface`. The menus' tint must give base numbers (`test_bar_menu_glass.sh`), so this is left.
- **Theme colours inside bar widgets:** Pomodoro's `phaseColor` (colPrimary/colTertiary), Resources' warning (colError) and Media (colPrimary) could read `scheme.accent`/`scheme.error`. That would change rest-state pixels on flipped glass, against "nothing looks different at rest", so it is deferred.
- **A narrow race at reload or showBackground off then on:**
  - `withdraw()` removes the file with a detached `rm`. The next write comes at least 100 ms later (the writer timer), so the `rm` has that long to finish.
  - It finished in time in every run, including the light session's reload. An `rm` slower than 100 ms would delete the new file until the next change.
  - `execDetached` is used because it is what still runs when the shell quits.
- **The `kiri-voice` rule** takes effect once Kiri names its layer `kiri-voice` (job C).
- **Wording:** `test_bar_tone_fade.sh` prints "...element and accent: missing " with an empty list when it passes. It reads oddly but is harmless.
- **The founder's binary:** hyprshot ran with `HYPRSHOT_SHELLD=/home/userx/.local/bin/koompi-shelld`, read and executed inside the nested session only and never written.
- **The light palette:** made with `matugen color hex "#6750a4" -t scheme-neutral -m light --dry-run --json hex` under a throwaway HOME. It was rendered into the repo's `matugen/templates/colors.json` shape and seeded into the nested HOME, and the shell was reloaded with `printf '\n' | tee -a` on a scratch copy of `shell.qml`.
- **Cleanup:** nothing was deleted by hand. hyprshot's work dirs (`/tmp/hr.lZu0TU`, `/tmp/hr.LYuTne`) were removed by its own trap and are confirmed gone. The tests clean their temp dirs in traps. Evidence is kept under `/home/userx/.tmp/A-handoff/` and in the scratchpad.
- **The live session** was not touched: no hyprctl against it, no qs IPC, and no writes under `~/.config`, `~/.local` or `/run/user/1000`.
