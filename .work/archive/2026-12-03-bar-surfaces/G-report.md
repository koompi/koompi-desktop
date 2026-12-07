# Job G report: tray icons and the low-battery notice

Worker: Opus, worktree branch `worktree-agent-a0700553d082a0056`, base `2ee4d025e` (confirmed with `git log --oneline -1` before any work).

## Commits

```
1147a6b13 battery: the low and critical notices leave once untrue
f2833a83a bar: a tray glyph takes the ink, an app's picture keeps its mark
```

`git diff --stat 2ee4d025e..HEAD | tail -1`:

```
 4 files changed, 695 insertions(+), 24 deletions(-)
```

`git diff --name-only 2ee4d025e..HEAD`:

```
dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayItem.qml
dots/.config/quickshell/koompi/services/Battery.qml
tests/test_battery_low_notice.sh
tests/test_tray_icon_tint.sh
```

None of the founder's nine files is in the diff. `git diff --name-only 2ee4d025e..HEAD -- <the nine paths>` printed nothing. The two source files are the two this job owns; the two tests are new.

## 1. Tray icons (`f2833a83a`)

### What changed and why

`dots/.config/quickshell/koompi/modules/koompi/bar/SysTrayItem.qml` (209 lines; the cap is 400):

- **:22-39, the colours.**
  - `reading` holds what the sampler found, and is null until it has read the icon. `isGlyph` comes from it.
  - `ink` is `barScheme.fg` and `ground` is `barScheme.worstCase`.
  - `inkIsLight` compares their luminance, not HSL lightness, so the ends swap at the true crossover while A's scheme fades.
  - `plateInk` is the contrast midpoint of the bar and the ink: the target luminance is `sqrt((Lbar+.05)(Link+.05)) - .05`, and the colour is mixed to it.
  - `darkEnd`/`lightEnd`:
    - A glyph gets ink at both ends.
    - A picture on a dark bar runs from plateInk to ink.
    - A picture on a light bar runs from ink to plateInk.
- **:41-44, `luminance()`.** A local WCAG relative luminance. I did not reuse `BarScheme.luminance`, because job A is rewriting BarScheme beside me.
- **:48-67, `read(data)`.** One pass over the icon's solid pixels (alpha 128 or more):
  - **Glyph:** fewer than 2% of the solid pixels stray more than 51/255 from the commonest 4-bit colour.
  - **Picture:** otherwise. The function also returns the picture's own grey span: the 2nd and 98th percentiles of the per-pixel mean of R, G and B, which is the grey Qt5Compat `Desaturate` produces. A span under 0.1 is not stretched.
- **:145-176, the sampler `Canvas`.** It is invisible and uses `Canvas.Immediate`.
  - Its `key` is the icon URL. The key is set only when the canvas is available, `tray.monochromeIcons` is on, the `IconImage` is `Ready`, and the canvas has a size.
  - A new key loads the URL into the canvas, draws it once, reads it, unloads it, and sets `root.reading`.
  - `loadImage`/`onImageLoaded` cover sources that load asynchronously. The `image://qspixmap/...` pixmaps that SNI apps send load synchronously.
  - If the canvas cannot read the image, it falls back to glyph, which is the old behaviour (tinted).
- **:178-199, the monochrome `Loader`.**
  - The old `Desaturate{0.8}` and `ColorOverlay{fg}` are replaced by `Desaturate{1}` and then `LevelAdjust`:
    - The input levels are the picture's grey span.
    - The output runs from `darkEnd` to `lightEnd`, with output alpha 0 to 1 so the icon's alpha passes through unchanged.
  - The group is hidden until `reading` is set, so a plate never shows as a square for a frame.
- **Unchanged:**
  - The `IconImage` and the `extension` fallback glyph.
  - The menu `Loader`, `onPressed` and `onEntered`/`PopupToolTip`. The diff hunks are only at :22-70, :145-177 and the effect block.
  - With `tray.monochromeIcons` off, the Loader is inactive and the sampler's key is empty, so nothing runs and the plain `IconImage` draws as before.

**How a dark plate stays visible on a dark bar, and a light one on a light bar.** A picture is stretched to its own darkest-to-lightest and mapped onto the pair (plateInk, ink).

- Its darkest part on a dark bar, or its lightest part on a light bar, is drawn at plateInk. That is never the bar's colour: it sits at the bar-to-ink contrast midpoint.
- The opposite extreme gets the ink.
- So a dark plate on a dark bar becomes a mid grey with its light mark in ink.
- A light plate on a light bar becomes a mid grey with its dark mark in ink.
- Each step holds about sqrt(bar-to-ink contrast). Computed for the probe's two tones:

| tone | ink | ground (worstCase) | ink/bar | plateInk | plate/bar | ink/plate |
|---|---|---|---|---|---|---|
| dark (unflipped) | #e6e1e1 | #2d3732 | 9.5:1 | #7a7e7b | 2.98:1 | 3.19:1 |
| light (flipped) | #141816 | #f6f8fb | 16.8:1 | #727575 | 4.37:1 | 3.86:1 |

These ratios are measured against `worstCase`, the bar's worst column. On the solid dark bar (#08140e in the shots), the plate stands off further.

**My first cut was weaker, and the test caught it.** It used a plain 50/50 mix and no stretch. On the dark bar, the navy plate and its white mark landed only 0.25 apart in luma (levels 0.62 and 0.88), and the check failed. Stretching to the picture's own span and using the contrast midpoint moved it to 0.47 and 0.88.

### How an icon is classed, and what it costs

- **Once per picture the app sends.** The key is the icon URL. Quickshell gives each new pixmap a new `image://qspixmap/<n>/<serial>` URL, so a status change re-reads the icon and nothing else does. The bar's colours are not in the key, so A's fade never re-reads pixels. During a fade, the colour bindings re-evaluate a few `Math.pow` calls per item, which is the same kind of work the old `ColorOverlay{color: fg}` binding did.
- **Per read, on the GUI thread:**
  - one `drawImage` into a canvas the size of the item (20×20 in the probe; up to 20 × the bar height in the bar);
  - one `getImageData`;
  - one loop over at most about 800 pixels into a histogram with at most 4096 keys, plus one filter;
  - for a picture only, a sort of at most about 800 greys.
  - That is well under a millisecond.
- **Memory:** the canvas keeps one QImage of its own size (about 1.6 KB at 20×20). The loaded pixmap is unloaded straight after the read, so the canvas does not collect one entry per icon change.
- **No per-frame work:** the Canvas paints only on `requestPaint`, and `requestPaint` is only called on a key change or an image-loaded signal.

### The test: `tests/test_tray_icon_tint.sh`

Under KWin `--virtual` on a private bus (`tests/private-bus.conf`), with its own HOME and runtime dir:

- **Fixtures.** Four python3 gi StatusNotifierItems with an IconPixmap only (ARGB32, 64 px), generated with `magick`:
  - a white glyph (ring and dot) on clear;
  - the same glyph in black;
  - a dark plate: navy #1f2a44 rounded, with a white disc and an orange bar;
  - a light plate: #eef0f3, with a dark disc and a blue bar.
  - The fourth fixture goes beyond the three the job file lists. It checks "a light plate on a light bar".
- **Probe.** It opens two windows: `BarScheme{flipped:false}` (dark) and `BarScheme{flipped:true}` (light). Each is grounded in `worstCase` and holds a row of real `SysTrayItem`s fed from `SystemTray.items`. The probe grabs each item.
- **Python checks on the pixels:**
  - **Glyphs:** every solid pixel is within ±8 of `fg`, and coverage is under 70%.
  - **Plates:** at least 70% solid, and at least two luma levels (bins of 0.05) more than 0.25 apart, each covering 5% or more of the icon.
  - **Plate vs bar:** the plate's commonest level stands more than 0.25 off the bar.
  - **Tones:** the two grounds really are dark and light.
- **Monochrome off.** The probe then sets `tray.monochromeIcons` off: the plate comes back navy and orange, and the black glyph comes back black.
- **Log.** It fails on any `Binding loop`, `TypeError`, `ReferenceError`, `Cannot assign` or `is not a type`, and on a `WARN` naming SysTrayItem.qml or the probe.
- **Keeping output.** `TRAY_SHOTS=<dir>` keeps the grabs and qs.log, following `test_bar_wiring`'s `BAR_SHOT`.

**On base** (`2ee4d025e`'s SysTrayItem.qml swapped in, everything else the same), exit 1:

```
ICON unflipped koompi-test-plate-dark glyph=undefined size=20x20 source=image://qspixmap/4/1
...
FAIL: dark bar: plate-dark keeps its light and dark, levels 0.88 (each over 5%), 92% solid
FAIL: dark bar: plate-light keeps its light and dark, levels 0.88 (each over 5%), 92% solid
FAIL: light bar: plate-dark keeps its light and dark, levels 0.07 (each over 5%), 92% solid
FAIL: light bar: plate-light keeps its light and dark, levels 0.07 (each over 5%), 92% solid
ok   dark bar: glyph-white is the ink #e6e1e1 on 63 solid px, 0 off it, 26% covered
ok   dark bar: glyph-black is the ink #e6e1e1 on 63 solid px, 0 off it, 26% covered
...
```

On base, each plate is one flat level: the solid square.

**With the fix**, exit 0:

```
ok   source: the fallback glyph stays, no Behavior on the scheme's colours
TONE unflipped fg=#e6e1e1 ground=#2d3732
ICON unflipped koompi-test-glyph-white glyph=true greys=0.00..1.00 size=20x20 source=image://qspixmap/4/1
ICON unflipped koompi-test-glyph-black glyph=true greys=0.00..1.00 size=20x20 source=image://qspixmap/3/1
ICON unflipped koompi-test-plate-dark glyph=false greys=0.18..1.00 size=20x20 source=image://qspixmap/1/1
ICON unflipped koompi-test-plate-light glyph=false greys=0.10..0.94 size=20x20 source=image://qspixmap/2/1
TONE flipped fg=#141816 ground=#f6f8fb
...
PROBE DONE
ok   dark bar: glyph-white is the ink #e6e1e1 on 63 solid px, 0 off it, 26% covered
ok   dark bar: glyph-black is the ink #e6e1e1 on 63 solid px, 0 off it, 26% covered
ok   dark bar: plate-dark keeps its light and dark, levels 0.47, 0.57, 0.68, 0.88 (each over 5%), 92% solid
ok   dark bar: plate-dark's plate at 0.47 stands off the bar at 0.21
ok   dark bar: plate-light keeps its light and dark, levels 0.47, 0.68, 0.78, 0.88 (each over 5%), 92% solid
ok   dark bar: plate-light's plate at 0.88 stands off the bar at 0.21
ok   light bar: glyph-white is the ink #141816 on 63 solid px, 0 off it, 26% covered
ok   light bar: glyph-black is the ink #141816 on 63 solid px, 0 off it, 26% covered
ok   light bar: plate-dark keeps its light and dark, levels 0.07, 0.17, 0.28, 0.47 (each over 5%), 92% solid
ok   light bar: plate-dark's plate at 0.07 stands off the bar at 0.97
ok   light bar: plate-light keeps its light and dark, levels 0.07, 0.28, 0.47 (each over 5%), 92% solid
ok   light bar: plate-light's plate at 0.47 stands off the bar at 0.97
ok   monochrome off: the plate is its own navy on 59% and orange on 8%
ok   monochrome off: the black glyph is black on 63 solid px
ok   the two tones are a dark bar and a light bar: unflipped 0.21, flipped 0.97
ok   headless: glyphs take the ink, pictures keep two levels on a dark bar and a light one
```

The full logs are `/home/userx/.tmp/G-handoff/tray-base.log` and `/home/userx/.tmp/G-handoff/tray-fix.log`.

### The tray's menu and tooltip

Their code is byte-identical to base (see the hunks above). The new Canvas and Loader are plain Items with no mouse handling, so hover and clicks still land on the root `MouseArea`.

I did not exercise the menu or the tooltip in a test. The fixtures publish `Menu=/NO_DBUSMENU`, and a hover cannot be driven in the probe without a pointer. `test_bar_wiring` (the full bar with SysTray) still passes.

## 2. The low-battery notice (`1147a6b13`)

### What changed and why

`dots/.config/quickshell/koompi/services/Battery.qml` (136 lines):

- **:55-82, tagging and withdrawing.**
  - `notice(tag, summary, body)` sends what the old handlers sent, plus `--hint=string:koompi-tag:<tag>`. Before sending, it withdraws any older notice with the same tag.
  - `lowNoticeStale` and `criticalNoticeStale` become true when the battery is no longer low (or critical) and unplugged.
  - On that edge, `withdraw()` calls `Notifications.discardNotification(id)` for each list entry whose `koompi-tag` hint is stale. That removes the entry from `list` (and so from `popupList`) and dismisses the server's object.
  - A `Connections` on `Notifications.notify` repeats the reconcile, so a notice that lands after the charger went in is withdrawn as it arrives.
- **Matching is by tag only.** It reads `notification.hints["koompi-tag"]`, never the words. A notice from another app reading "Low battery" is never touched.
- **:84-97, the low and critical handlers.** They call `notice()`. The sound and `fireHook` calls are unchanged and still run once per rising edge of `isLowAndNotCharging` / `isCriticalAndNotCharging`.
- **The critical notice had the same fault** (it was never withdrawn, as base shows), so it gets the same fix.
- **`sentNotice`.** Only a process that has sent a notice touches `Notifications`. The standalone Settings window (`settings.qml` → `PowerConfig` → `Battery`) loads this singleton too. An eager reference would start a second `NotificationServer` there, waiting to take over the bus name.
- **Kept as the other tests require:** `fireHook("battery-low")`, `"koompi-hook", event, "--"`, `ShellServices.power?.primary`, the `pack` reads, `isPluggedIn`. There is no `Process {` and no `FileView {` (test_battery_health and test_osd_cli both pass).

### The test: `tests/test_battery_low_notice.sh`

Under KWin `--virtual` on a private bus:

- **Battery.** A `koompi-shelld` stand-in reads its charge from a mode file: above (80%), low (10%), plugged-low, critical (4%), plugged-critical.
- **Notices.** The real `notify-send` delivers to the real `Notifications` server in the probe.
- **Shims.** `ffplay`, `koompi-hook`, `systemctl` and `loginctl` are logging shims.
- **Config.** `sounds.battery` on, `battery.automaticSuspend` off. The 4% charge stays above the 3% suspend mark, and the test asserts that nothing reached for suspend.
- **Probe log.** The probe logs the notice's whole life (list and popups) at each step.
- **After the run**, bash counts the hooks and sounds.

**The notice's life, with the fix** (exit 0):

```
LIFE start, 80% on battery  charge=80% charging=false  list=[]  popups=[]
LIFE 10% on battery  charge=10% charging=false  list=[Shell:Low battery#1(battery-low)]  popups=[Shell:Low battery#1(battery-low)]
LIFE another app says the same words  ...  list=[Shell:Low battery#1(battery-low), Other:Low battery#2]  popups=[...same...]
LIFE charger in at 10%  charge=10% charging=true  list=[Other:Low battery#2]  popups=[Other:Low battery#2]
LIFE unplugged, still 10%  charge=10% charging=false  list=[Other:Low battery#2, Shell:Low battery#3(battery-low)]  popups=[...same...]
LIFE 80% on battery  charge=80% charging=false  list=[Other:Low battery#2]  popups=[Other:Low battery#2]
LIFE 4% on battery  charge=4% charging=false  list=[Other:Low battery#2, Shell:Low battery#4(battery-low), Shell:Critically low battery#5(battery-critical)]  popups=[...same...]
LIFE charger in at 4%  charge=4% charging=true  list=[Other:Low battery#2]  popups=[Other:Low battery#2]
PASS ... (15 checks) ... PROBE OK
hooks low/critical: 3 1, sounds low/critical: 3 1, chimes plug/unplug: 2/1
ok   headless: the low and critical notices leave on the charger or a charge above the mark, come back fresh, and leave another app's alone
```

**On base** (`2ee4d025e`'s Battery.qml swapped in), exit 1:

```
FAIL: Battery.qml sends its notices without a tag to withdraw them by
FAIL the notice carries the battery-low tag
LIFE charger in at 10%  charge=10% charging=true  list=[Shell:Low battery#1, Other:Low battery#2]  popups=[Shell:Low battery#1, Other:Low battery#2]
FAIL the charger withdraws the notice from the list  count=1
FAIL and from the popups
FAIL going low again sends one fresh notice  count=2
FAIL rising above the low mark withdraws it  count=2
FAIL critical sends one low and one critical notice  low=3 critical=1
FAIL the charger withdraws both  low=3 critical=1
PROBE FAILED 7
hooks low/critical: 3 1, sounds low/critical: 3 1, chimes plug/unplug: 2/1
```

The hook and sound counts are identical on base and on the fix: three going-lows and one going-critical. That shows "once per going-low, as today" is kept.

The full logs are `/home/userx/.tmp/G-handoff/battery-base.log` and `/home/userx/.tmp/G-handoff/battery-fix.log`.

## Motion proofs

Neither change adds a switch, so neither proof applies. Here is what stands in for them.

- **The tray colours have no animation of their own.**
  - `ink`, `ground`, `plateInk`, `darkEnd` and `lightEnd` are plain bindings on `barScheme.fg` and `barScheme.worstCase`.
  - There is no `Behavior` in SysTrayItem.qml, and the new test checks for one statically.
  - When A's scheme fades, the ends move on the scheme's own frames, in one progress with the rest of the bar.
  - `inkIsLight` flips where the two luminances cross. At that point both ends are nearly the same grey, so the swap does not jump.
  - I could not frame-sample this against A's fade, because the fade is not at my base.
- **Classification is not a visible switch.**
  - The tinted group is hidden until the first read, and the read happens in the canvas's polish pass when the image becomes Ready.
  - On a later icon change, the old reading stays until the new one replaces it. There is no fade and no hide.
  - I did not capture frames across an icon change; the harness has no way to make an SNI item change its icon on cue.
- **The battery notice withdrawal** removes the entry from the list. The popup's own exit path is untouched (`discardNotification` is the same call a click on close makes).

## Full suite

I ran the suite once, after both commits, with `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`. The log is `/home/userx/.tmp/G-handoff/suite.log`. Tail:

```
238 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_lazy_surfaces.sh test_shell_services.sh
```

Against the baseline on `a47974515` (`baseline-a4797.log`: 237 passed, 2 skipped, 2 failed, the failures being test_audiod_no_socket and test_shell_services):

- **The same two baseline failures**, unchanged: test_audiod_no_socket ("audiod does not build") and test_shell_services.
- **Two new tests**, both ok: test_tray_icon_tint and test_battery_low_notice.
- **test_lazy_surfaces failed once in the suite.** Every live check said `No running instances for ".../lazy_probe.qml"`, meaning its probe's qs instance was never reachable. Its "not built while closed" checks, which run before that, passed.
  - I then ran it alone three times under `heavy.sh`, and it passed all three (`lazy-rerun1.log`..`lazy-rerun3.log`).
  - Its probe loads the lazy panels, not the bar or the tray, and it does not touch Battery's notices.
  - I read this as a qs start-up flake under the suite's load, not a regression from this job. The lead should re-run it.

**After the suite**, run.sh reported that test_battery_low_notice "left 1 running, stopped: sleep(1)". That is the same leftover test_services_qml_bugs shows from the identical stand-in pattern: the stand-in's `sleep` outlived it.
- I fixed it in my test: the nap runs as a job the stand-in kills on TERM. I amended that into `1147a6b13`.
- A re-run with run.sh's own environment-marker sweep (`/home/userx/.tmp/G-handoff/leftover-check.sh`) reports `test exit=0, left running: nothing` (`battery-fix-2.log`).
- I did not re-run the whole suite after that amend; it only changes the test's stand-in loop.

## Touched tests re-run individually (all exit 0)

test_battery_health, test_power_profile, test_osd_cli (including its qmllint of Battery.qml), test_file_length, test_motion, test_translation_keys, test_private_bus (which statically checks the two new tests' kwin launches), test_notification_exec_hint, test_services_qml_bugs (its low-battery step now goes through `notice()`), test_bar_wiring.

The logs are in `/home/userx/.tmp/G-handoff/touched-*.log`.

`qmllint` on SysTrayItem.qml (`-I` with the shell root and the Qt 6 import path) shows only the warnings base already has: unqualified `Config`, `QObject.close` and the DBusMenuHandle assignment. None point at new logic, and there are no errors.

## Screenshots looked at

Every PNG below was opened and read.

**`/home/userx/.tmp/G-handoff/probe-rows-compare.png`.** The probe's rows at 4×. Top row: dark bar (#2d3732). Bottom row: light bar (#f6f8fb). Left half: base. Right half: fix.
- Base: both glyphs are correct (ink). Both plates are solid squares: light grey on the dark bar, near-black on the light bar.
- Fix, dark bar: the glyphs are unchanged. The navy plate is a mid grey with a light disc and a lighter bar. The light plate is light grey with a mid-grey disc and bar.
- Fix, light bar: the navy plate is near-black with a grey disc and a darker-grey bar. The light plate is mid grey with a near-black disc and a dark-grey bar.
- All four plates read as a tile with a mark, and stand off their bar.

**`/home/userx/.tmp/G-handoff/tray-compare.png`.** The real shell through `shellshot.sh` at 6× nearest, cropped to the tray (x 1555-1705, the top 40 px of 1920×1200). Rows are the dark theme and then a light matugen palette; left half is base, right half is the fix.
- I ran the full shell: dark, then light by copying a light `colors.json` into the nested state dir and reloading a scratch copy of the tree. Four fixture SNI items were on the bus.
- Same reading as the probe, on the real bar's solid ground (#08140e dark, light grey light).
- The moon glyph next to the tray is cut by the crop.

**`/home/userx/.tmp/G-handoff/bar-after-both.png`.** The whole bar strip, dark and light, after the fix. The tray sits left of the mode lights, and nothing else on the bar moved. Glyph icons are in the same ink as the bar's other glyphs.

**The shells' `qs.log`, before and after.** Both have the same 281 WARN/ERROR lines. After masking digits and temp paths, `diff` of the unique WARN/ERROR lines finds no differences other than the temp-dir names. Nothing names SysTrayItem, and there is no binding loop or script error.

**Raw material:**
- the probe grabs: `/home/userx/.tmp/G-handoff/shots-base/` and `/home/userx/.tmp/G-handoff/shots-fix/`;
- the shellshot frames: `/home/userx/.tmp/G-handoff/shell-before/` and `/home/userx/.tmp/G-handoff/shell-after/` (`dark.png`, `light.png`, `qs.log`);
- the fixture pictures and SNI script: `/home/userx/.tmp/G-handoff/fixtures/`.

## Translation.tr

- **Added:** none.
- **Orphaned:** none. The four strings ("Low battery", "Consider plugging in your device", "Critically low battery", "Please charge!\nAutomatic suspend triggers at %1%") are passed through `notice()` unchanged.
- `test_translation_keys` passes.

## OpenAI

Nothing in this job touches OpenAI. No confirmed-or-guess lines.

## Paragraph for `docs/navigation.md`

To go after the bar's right-end paragraph (line 110):

> With Monochrome tray icons on (`tray.monochromeIcons`, the default), a tray icon that is one flat colour on clear is drawn in the bar's ink, like the bar's own glyphs; an app's picture (a mark on a plate) is drawn grey with its own light and dark kept, its plate a mid grey that stands off the bar in either tone and its mark in the ink. Off, every icon keeps its colours. The battery's "Low battery" and "Critically low battery" notices leave the list and the screen once the charger is connected or the charge is back above the mark; going low again sends a fresh one.

## Not done, and residuals

1. **Restart variant (not fixed; edit proposed).** Notifications.qml persists every notice, including transient ones, and restores them without hints. A low notice that is in the list when the shell restarts comes back untagged, and no one withdraws it. The freedesktop spec says a transient notice bypasses persistence. The fix belongs in Notifications.qml (395 lines, not mine, near the 400 cap): in `stringifyList`, persist `list.filter((notif) => !notif.isTransient)` instead of `list`. This drops all transient notices from the saved file, which is what the spec intends. The lead can decide whether that belongs in this campaign.
2. **Settings process duplicate (pre-existing, slightly widened).** The standalone Settings window instantiates `Battery`. If it is open while the battery goes low, it sends its own notice, sound and hook, as on base. New: after it has sent one, a later plug-in makes that process instantiate `Notifications`, whose server waits for the bus name and stays inactive while the shell holds it. A real fix is a `Battery`-loads-only-in-the-shell gate (for example, a `load()` the shell calls, as other services do). That is outside this job's files.
3. **"Battery full / Please unplug the charger"** has the same never-withdrawn fault. It is out of this job's scope and not fixed. The same `notice()` would cover it with a `battery-full` tag that goes stale on `!isFullAndCharging`.
4. **Menu and tooltip** were not driven in a test (see above). Their code is unchanged.
5. **Motion frames** were not captured (see Motion proofs). Nothing new animates.
6. **Tooling mismatch.** The global preference is `uv`. The new tests follow the project's convention (`python3 -I` with system gi, as `test_island_media.sh` does) because the suite runs them that way.
7. **Light palette for the shots.** It was made by `matugen color hex '#4a6b5d' -m light --dry-run --json hex` under a throwaway HOME (`/home/userx/.tmp/G-handoff/fixtures/light-colors.sh`). The founder's wallpaper palette was not used.
