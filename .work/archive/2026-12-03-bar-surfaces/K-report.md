# K: scale per monitor in Settings > Displays

Branch `worktree-agent-aedcdb12065bd83c9`, base `ed57308c4` (confirmed with `git log --oneline -1` before any change).

## What changed and why

**The tool, `dots/.local/bin/koompi-displays`** (commit 9a1e13a9c)

- `koompi-displays scale <monitor> <value>` (`cmd_scale`, line 304; the plan is `scale_program`, line 276).
  - It applies the new scale with the monitor's own mode, position and turn. It waits until `hyprctl monitors -j` shows it (`wait_for_layout`, line 114), then arms the same pending record and deadline as `rate`.
  - `keep` writes the change. `revert`, the timeout or a crash put the old scale back.
  - The record now has a `kind`. Keep, revert and the timer each take the record by renaming it, so none of them acts twice.
  - Only one change can wait at a time, across rate and scale (`refuse_if_pending`, line 172).
- Refusals go to stderr and say why. When there is one, the refusal names the scale Hyprland would use instead (lines 285-288, 296):
  - `X mirrors another display; change the scale of that one`
  - `V is below 0.25, the smallest scale Hyprland takes`
  - `X cannot use scale V: scales go in steps of 1/120 (Hyprland would use N instead)`
  - `X cannot use scale V: WxH does not divide by it into whole pixels (Hyprland would use N instead)`. When no step near it works, the bracket says `and no scale near it does` instead.
  - `the displays beside X do not fit around it at scale V`
- Neighbours (line 292).
  - Every display entirely right of the scaled one moves by its change in logical width.
  - Every display entirely below it moves by its change in logical height.
  - The scaled display's top-left stays put, so displays left of it and above it never need to move.
  - Logical sizes use the 1/120 step and swap width and height for a turned display (`logical()`, `JQ_SCALE` prelude).
- The target and every moved display go in one `hyprctl eval` (line 108).
  - That is one reload, so Hyprland never sees a moment where they overlap.
  - Each `hl.monitor` call is keyed by the display's own rule (`desc:...` when the description is unique), and carries its transform.
  - So a reverted rule left in Hyprland's memory matches no other display on that port, and a turned display keeps its turn.
- `place` now measures its anchor through the same `logical()` (line 216). It used to use `width/scale|floor` and ignored the turn.
  - hyprctl reports 160/120 as 1.3333334, so the old code put a display beside a 4/3-scaled one 1 px short (1439 instead of 1440).
  - It measured a turned display by its unturned width.
  - The new last case of `test_displays_scale.sh` covers both.
- `tests/displays-hyprctl`, the fake: it now handles several `hl.monitor` calls in one eval, `desc:` outputs (matched by description prefix, as Hyprland does) and `transform`.

**The row** (`modules/settings/DisplaysScaleRow.qml`, new, 164 lines; `display-scale.js`, new, 72 lines; `DisplaysConfig.qml`)

- A Scale row sits in each monitor's block, above Refresh rate (`DisplaysConfig.qml`, the `DisplaysScaleRow` before the Refresh rate subsection). It is hidden when the mode allows only 100%.
- Each choice shows its percent, "Recommended" on the one Hyprland's `auto` would choose, and "Looks like WxH".
- Segmented pills are used when there are four choices or fewer and the pills fit the row's width. Otherwise each choice gets its own line: a radio, then the size, and the sizes all start at one edge.
- Pills are sized from both of their lines, and all pills share one height. The first version sized them from one line of `buttonText`, so they covered each other; the shots showed it and a new check now catches it (see Tests).
- A click runs `koompi-displays scale` through the page's existing runner.
  - The strip is the rate's NoticeBox, reworded: "**Keep this scale?** 150% now. Going back to 125% in 14 s", with Keep and Revert.
  - While anything is waiting, another click starts no tool call.
  - Tool errors show under the row.
- `DisplaysConfig.qml` changes:
  - `scaleText()`
  - `answer()` and `commandFinished` route on the record's `kind`
  - the rate strip shows only for a rate record
  - the details line now reads "Scale 125%" instead of "Scale 1.25"

**Manual:** `docs/manual/11-settings-and-help.md`, new section "Bigger or smaller on one screen".

## What Hyprland accepts as a scale, and how I found out

I did not take this from the docs. Three sources agree:

1. **Source:** `src/output/Monitor.cpp` at Hyprland commit 11cbc6c5 (fetched read-only into my scratchpad), `CMonitor::applyMonitorRule`.
   - It keeps a scale when `pixelSize / scale` is whole in both axes, computed in float.
   - Otherwise it rounds `scale*120` and checks that step in doubles. If the step fails, it searches up, then down, ±1..89 steps of 1/120, and runs the first scale that divides cleanly. With notifications on, it also shows the red "using suggested scale" notice.
   - If nothing in ±89 steps divides, it logs "failed to find a clean divisor", queues an error overlay and falls back to `getDefaultScale()`.
   - `Parser.cpp`: a scale below 0.25 is "invalid scale" and becomes 1.
   - `getDefaultScale()`: PPI from the EDID physical size. Above 200 gives 2, above 140 gives 1.5, anything else 1. That is what I mark Recommended.
2. **Binary:** `/usr/sbin/Hyprland` (0.57.2-2, built 2026-11-25) carries the same three strings:
   - "Invalid scale passed to monitor, {} found suggestion {}"
   - "... failed to find a clean divisor"
   - "Invalid scale passed to monitor {name}: {scale}, using suggested scale: {fixed_scale}"
3. **Nested Hyprland 0.57.2 with two outputs** (`tests/test_displays_scale_nested.sh`):
   - 1.25, 1.5, 1.6, 1.6667 and 2 on 1920x1200 run exactly as asked.
   - 1.75 is refused by the tool, and Hyprland given 1.75 directly runs 1.6666666.
   - 1.17 is refused, and Hyprland runs it at 1.2. In both cases that is the scale the tool's message named.

Gaps and edge behaviour:

- `debug:disable_scale_checks` turns Hyprland's check off. The tool still refuses, which is the safe side.
- hyprctl reports scales as float32 (1.6666666, 1.3333334), so the tool and the row compare `round(scale*120)` and never the float.
- The tool sends a 1/120 step as its exact double (200/120 is `1.6666666666666667`). `Hyprland --verify-config` accepts the file that `keep` writes.

## The choices per mode

The rule: the usual steps 1, 1.25, 1.5, 1.75, 2, 2.5 and 3, each snapped the way Hyprland snaps it. A step is kept when its logical size is still at least 1024x640, whichever way the display is turned. Duplicates collapse, and the current scale is always listed.

| Mode (physical size) | Choices, * = Recommended | Looks like |
|---|---|---|
| 1920x1080 (530x300 mm, about 92 ppi) | 100%*, 125%, 150%, 167% | 1920x1080, 1536x864, 1280x720, 1152x648 |
| 1920x1200 (300x190 mm, about 160 ppi, the founder's laptop) | 100%, 125%, 150%*, 167% | 1920x1200, 1536x960, 1280x800, 1152x720 |
| 1680x1050 (470x300 mm) | 100%*, 125%, 150% | 1680x1050, 1344x840, 1120x700 |
| 2560x1440 (600x340 mm, about 109 ppi) | 100%*, 125%, 160%, 167%, 200% | 2560x1440, 2048x1152, 1600x900, 1536x864, 1280x720 |
| 2560x1600 (290x180 mm, about 208 ppi) | 100%, 125%, 160%, 167%, 200%*, 250% | down to 1024x640 |
| 3840x2160 (600x340 mm, about 163 ppi) | 100%, 125%, 150%*, 167%, 200%, 250%, 300% | down to 1280x720 |
| 3840x2160, no physical size | the same 7, none Recommended | |
| 1366x768, 1280x720 | 100% only, so the row is hidden | |
| 1920x1080 turned, now at 133% | 100%*, 125%, 133% (the current one), 150%, 167% | 1080x1920 ... 648x1152 |

Notes on the table:

- On 1920x1080 and 1920x1200, 1.75 snaps to 167% (200/120). 200% would leave 960x540 or 960x600, so it is not offered.
- On 2560x1440, 1.5 snaps to 160% because 1440/1.5 is not whole.

The test exercises the 1920x1080, 1920x1200, 1680x1050, 2560x1440, 3840x2160 and 1366x768 rows. I checked the rest by running `display-scale.js` under bun.

## Persisting, and a second display on the same port

- `keep` writes through the same `persist_layout` as `place` and `rate`:
  - rules are keyed `desc:<description>` when the description is unique
  - unknown keys (vrr, bitdepth, cm, icc...) are carried over
  - the rules of absent displays stay
- `tests/test_displays_desc.sh` has two new cases:
  - "the WAM's kept 1.25 is not taken by the Samsung on HDMI-A-1". An awk matcher emulates Hyprland's newest-first, desc-prefix matching. The Samsung keeps its own rule and the WAM its own.
  - "an old port-keyed file". See the next section.
- The UI test checks that `monitors.lua` after keep is exactly the two desc rules, and that the first eval was `hl.monitor({output = "desc:WAM HDMI 18250023", ..., scale = 1.5, transform = 0})`, not a port rule.

## Existing users: the migration answer

**No migration is needed. Nothing goes in `docs/agents/migrations.md`.**

What happens to a port-keyed file, like the founder's two rules from 2026-08-29 (`HDMI-A-1` 1920x1080@60 at 0x0 scale 1, `eDP-1` 1920x1200@60 at 0x1080 scale 1):

- Until the first change, nothing changes. Hyprland reads the file as before, so whatever display is on HDMI-A-1 gets that rule, as it does today.
- On the first `place`, `rate` or `scale` that is kept, every display that is plugged in gets rewritten as its own `desc:` rule, with its extra keys carried over.
  - The port rule a present display matched is dropped.
  - Rules for other ports that no present display uses stay.
- The display on HDMI-A-1 at that moment (say the WAM) gets its own rule. The other one (the Samsung) then has no rule.
  - The next time the Samsung is plugged in, Hyprland gives it the generic fallback: preferred mode, placed to the right, scale from its PPI.
  - Once it is placed or scaled once, it has its own rule too.
- The test proves this case, the second case in `test_displays_desc.sh`: the first change converts both present displays, moves eDP to 0x864, and the absent Samsung gets no rule.

Why no migration:

- A port rule does not say which of the displays that took turns on that port it was meant for. A migration would have to guess, and the wrong guess gives one monitor the other's layout.
- The file is machine-local and the first change fixes it from facts: the display that is actually plugged in.
- With no migration, an existing user gets their current layout unchanged until they touch Displays, and nothing changes in the meantime.

## Pre-existing issues found, not fixed (outside this job's change)

- **`rate` and `place` apply by port name.**
  - `apply_mode`, line 82, does `hl.monitor({output = "HDMI-A-1", ...})` with no transform.
  - A turned display that is placed, or whose rate is switched, runs unturned until the next config reload.
  - A rule applied by port during the session also matches a different display later plugged into that port, until the next reload.
  - `scale` does not have either problem. The fix would be for `apply_mode` to take the rule key and transform the way `apply_rules` (line 108) does. I left it because it changes `rate` and `place` behaviour beyond this job; it needs its own test.

## Strings added (`Translation.tr`), none orphaned

New keys, not in `translations/en_US.json`. **`tests/test_translation_keys.sh` will fail until the lead adds them**; I may not edit `translations/`:

| Key | de_DE (used in the shots) | km_KH (used in the shots; no km_KH.json ships) |
|---|---|---|
| `Scale` | Skalierung | មាត្រដ្ឋាន |
| `Keep this scale?` | Diese Skalierung beibehalten? | រក្សាមាត្រដ្ឋាននេះទុកឬ? |
| `Looks like %1` | Wirkt wie %1 | មើលទៅដូច %1 |
| `Recommended` | Empfohlen | បានណែនាំ |
| `%1%` | %1 % | %1% |

Reused unchanged:

- `Scale %1`: the argument is now "125%" instead of "1.25". The shipped de_DE value is the untranslated "Scale %1", so the shot shows "Scale 125 %".
- `%1 now. Going back to %2 in %3 s`, `Keep` and `Revert`.

None orphaned: no string was removed or stopped being used.

## The paragraph for `docs/navigation.md` (not mine to edit)

> Settings, Displays changes one monitor at a time through `koompi-displays` (`dots/.local/bin/`), which talks to Hyprland only with `hyprctl eval` and writes `~/.config/hypr/monitors.lua` only when a change is kept. Scale and Refresh rate switch the display at once and ask "Keep this ...?"; Revert, or 15 seconds without an answer, puts the old one back (the countdown runs in the tool, so closing Settings does not stop it), and only one change waits at a time. A kept change is saved under that display's own `desc:` rule, so another monitor that later uses the same port keeps its own. Scale lists only the 1/120 steps Hyprland keeps as they are and that leave at least 1024x640, marks the one Hyprland's auto would choose as Recommended, says what each looks like, and moves the displays right of or below the scaled one so they still touch.

## Motion

Nothing new animates.

- The pills reuse `SelectionGroupButton`/`GroupButton`, whose toggled colour and radius already run on `Appearance.animation.elementMoveFast`.
- The list reuses `StyledRadioButton`.
- The strip is the same NoticeBox in a Loader as the rate's, and it appears without a transition, like the rate's.
- I turned off the inherited implicit width and height animation on these pills (`enableImplicitWidthAnimation`/`enableImplicitHeightAnimation: false`).
  - These pills never bounce (`bounce: false`), so the only size change they ever see is the shared-height measurement landing after load.
  - Left on, that one measurement would animate on clickBounce at first show.
- No colour set, surface or shape switch was added, so the motion test and frame proofs do not apply.

## Commits and diff

- `9a1e13a9c` displays: scale one monitor, keep or revert it like a rate, and move the displays beside it to stay touching
- `6d4e1f160` tests: place beside a display at 4/3 or turned starts at its shown edge
- `1604969c4` settings: a Scale row per monitor, above Refresh rate, with what each scale looks like and Keep or Revert

`git diff --stat ed57308c4..HEAD | tail -1`: `11 files changed, 1075 insertions(+), 41 deletions(-)`

`git diff --name-only ed57308c4..HEAD`:

```
docs/manual/11-settings-and-help.md
dots/.config/quickshell/koompi/modules/settings/DisplaysConfig.qml
dots/.config/quickshell/koompi/modules/settings/DisplaysScaleRow.qml
dots/.config/quickshell/koompi/modules/settings/display-scale.js
dots/.local/bin/koompi-displays
tests/displays-hyprctl
tests/test_displays_desc.sh
tests/test_displays_rate.sh
tests/test_displays_scale.sh
tests/test_displays_scale_nested.sh
tests/test_displays_scale_row.sh
```

None of the founder's nine files is in that list. `translations/` and `docs/navigation.md` are untouched.

Line counts are under the caps:

- `koompi-displays`: 363 (bash, cap 400)
- `DisplaysConfig.qml`: 360
- `DisplaysScaleRow.qml`: 164
- `display-scale.js`: 72
- `test_displays_scale_row.sh`: 324

## Tests

Every run that starts `kwin_wayland`, `Hyprland` (including `--verify-config`) or `qs` went through `.work/tools/heavy.sh` in two queued batches. Logs: `/home/userx/.tmp/K-handoff/batch1.log`, `batch2.log`. Each batch line runs under `env -u HYPRLAND_INSTANCE_SIGNATURE`. I did not run the full suite.

Final runs on the committed code (`batch2.log`):

- `tests/test_displays_scale.sh`: 10 PASS. Tail:
  ```
  PASS a scale between steps is sent and saved as its 1/120 step
  PASS place measures its anchor as the scale and turn the compositor shows it
  ok   displays scale: one display scaled, its neighbours kept touching, kept, reverted, expired and refused as above
  ```
- `tests/test_displays_desc.sh`: 13 PASS. Tail:
  ```
  PASS a scale kept for one display on a port is not taken by another display on that port
  PASS an older port-keyed file: the first change gives the displays present their own rules, and an absent display on the port gets none
  ok   displays desc: rules follow the display, absent displays keep theirs, mirrors follow their source, a kept scale stays with its display, the same monitors write the same file
  ```
- `tests/test_displays_rate.sh`: all PASS, exit 0. One grep was retargeted to the new message "no change is waiting"; it proves the same thing.
- `tests/test_displays_persist.sh`: `displays persist test passed`, exit 0. It starts no compositor, so I ran it directly.
- `tests/test_displays_scale_row.sh`: 30 PASS, exit 0. Tail:
  ```
  PASS each pill holds both its lines and no pill covers another: [[0,181,54],[183,137,54],[322,137,54],[460,137,54]]
  PASS 1680x1050's three choices show as three pills, 3 choices, 3 pills in 600 px
  PASS each of them holds both its lines, none covers another, all one height: [[0,181,54],[183,137,54],[322,137,54]]
  PASS in the list every size starts at one edge: [205,205,205,205,205,205,205]
  ...
  PASS a switch the compositor ignored says so under the row, got "Virtual-1 did not switch to scale 1.25"
  PASS and the message is on screen
  ok   displays page: a Scale row per monitor with the scales its mode takes, the size each looks like, Keep or Revert after a change
  ```
- `tests/test_displays_rate_row.sh`: all PASS, exit 0. This is the rate row on the same page, still intact.
- `tests/test_displays_scale_nested.sh`, in a real Hyprland 0.57.2 nested in headless KWin, two outputs (WAYLAND-1 1920x1200, plus HEADLESS-1 from `hyprctl output create headless`). Batch1, second run:
  ```
  PASS a real Hyprland scales one display, moves the other to its new edge without overlap, and revert puts both back
  PASS with no answer the old scale and place come back by themselves
  PASS keep writes the scale and the moved display into monitors.lua, and Hyprland parses it
  note: 1.75 on 1920x1200: refused, Hyprland runs it at 1.6666666
  note: 1.17 on 1920x1200: refused, Hyprland runs it at 1.2
  PASS every scale the tool takes runs as asked, and every one it refuses Hyprland moves to the scale the tool named
  ok   displays scale nested: ...
  ```
  - Its first run failed the timeout case: `FAIL: no answer, and WAYLAND-1 is at 1, HEADLESS-1 at x 1920`. The values in that message are the correct ones.
  - The cause was the test: the timer takes the record before it applies the old layout, so the test checked in between. The test now waits up to 6 s for the layout, and the rerun passed.

Static tests: running `test_file_length`, `test_private_bus`, `test_nested_hyprland_quiet` and `test_translation_keys` was refused by the permission check. I did not retry or route around it. See "Could not do".

### Failing on the base (before and after)

- **Tool:** `tests/test_displays_scale.sh` on the base tool fails every case. Full output is in `/home/userx/.tmp/K-handoff/scale-test-on-base.txt`; `scale-test-on-base-2.txt` adds the place case. Excerpt:
  ```
  FAIL: scale eDP-1 1.25 exited 1: usage: koompi-displays place <monitor> <left|right|above|below> [anchor]
  FAIL: keep exited 1: koompi-displays: no refresh-rate change is waiting; it already went back
  FAIL: a turned display beside the scaled one was moved without its turn:
  ```
  The place change, base tool against the new tool, both with the fake hyprctl:
  ```
  base, anchor at 1.3333334:  hl.monitor({output = "HDMI-A-1", ..., position = "1439x0", scale = 1.25})
  base, anchor turned:        hl.monitor({output = "HDMI-A-1", ..., position = "1920x0", scale = 1.25})
  new,  anchor at 1.3333334:  hl.monitor({output = "HDMI-A-1", ..., position = "1440x0", scale = 1.25})
  ```
  In the stub-PATH test harness, base `place` stops after the anchor's eval, so the new case's FAIL lines there show only that line. The direct run above shows the base values.
- **Row:** `tests/test_displays_scale_row.sh` against an export of `ed57308c4` with only the new test copied in fails. Output is in `/home/userx/.tmp/K-handoff/scale-row-on-base.txt`:
  ```
  FAIL step 0 never happened, pending null, failure null
  FAIL: the probe never finished
  FAIL: the Scale row does not match the contract above
  FAIL: the page's first request was not the tool's switch of that display alone to 1.5: ''
  ```

## Screenshots, each read in full

Final set: `/home/userx/.tmp/K-handoff/final/`. The earlier sets in `shots/` show the bug described below. No QML errors (TypeError, ReferenceError, binding loop, Cannot assign) appear in any `qs.log` or `settings.log`.

How they were taken:

- Settings shots: `shellshot.sh` with `KOOMPI_SETTINGS_PAGE=displays`.
  - A fake `hyprctl` answers only `monitors` and `eval`; everything else exits 1.
  - Light colours come from a matugen light `colors.json` copied in with a `run:` step.
  - Screen size: the KWin output really is 1366x768.
- Probe shots (rest, Keep strip, error): `qs` on a headless KWin 1366x768 with the same fake.
- Khmer and German strings come from a seed file in the throwaway XDG config. These are the proposed strings in the table above; nothing ships.

What I saw:

- **en, dark and light, 1366** (`final/en-*-1366`):
  - The page is 600 px wide. The Scale row is four pills: "100% · Recommended / Looks like 1920x1080", "125%" (toggled), "150%", "167%".
  - It sits above Refresh rate and ends inside the 600 px column, about 20 px short of its edge.
  - The toggled pill is fully rounded and the others are joined, as in the rate row.
- **de, dark and light** (`final/de-*-1366`, `final/probe-de-dark`): "Skalierung", "100 % · Empfohlen / Wirkt wie 1920x1080". The four pills fit in about 540 px. The details line reads "Scale 125 %", because de_DE's existing "Scale %1" value is untranslated.
- **km, dark and light** (`final/km-*-1366`, `final/probe-km-dark`):
  - "មាត្រដ្ឋាន", "100% • បានណែនាំ / មើលទៅដូច 1920x1080". Four pills, about 540 px, all one height (about 72 px, since Khmer lines are taller).
  - Nothing is clipped, and the coeng stacks render.
  - The strip reads "រក្សាមាត្រដ្ឋាននេះទុកឬ? / ឥឡូវ 150%។ ត្រឡប់ទៅ 125% វិញក្នុងរយៈពេល 14 វិនាទី", with រក្សាទុក and ត្រឡប់វិញ.
- **4K, dark and light** (`final/4k-*-1366`, `final/km4k-light-1366`):
  - Seven lines, each a radio and its percent, with "150% · Recommended" checked.
  - "Looks like 3840x2160" ... "1280x720" all start at one column, in Khmer too.
  - The Khmer Recommended line is a little taller than the others.
- **Strip** (`final/probe-*/strip.png`): "Keep this scale? 150% now. Going back to 125% in 14 s", with Keep and Revert. 150% is toggled. Refresh rate moves down below it.
- **Error** (`final/probe-*/error.png`): "Virtual-0 did not switch to scale 1" in the error colour under the pills, with 125% still toggled.
- **en 1920x1200** (`shots/en-dark-1920`, taken after the sizing fix): the same four pills, fitting.

The bug the first shots showed: `shots/probe-dark/rest.png` and `shots/de-dark-1366`, taken before the fix.

- The pills were sized from one line of `buttonText` (about 58 px wide, 36 px high).
- So "Looks like ..." spilled below them and each pill covered its neighbour's text.
- The fix sizes the pill from a centred two-line Column and gives every pill the tallest one's height.

**This bug did not reproduce in `test_displays_scale_row.sh`.** I ran the test on a copy of the row without the sizing lines three ways, and all three passed with pills correctly sized (181x54, or 177x50 with the user fonts):

- as is
- with the repo's fontconfig
- with the repo's fontconfig plus `~/.local/share/fonts`

Outputs: `scale-row-without-pill-size.txt`, `mut-fc.txt`, `mut-fonts.txt`. So the new checks ("each pill holds both its lines and none covers another, all one height" and "every size starts at one edge") guard the contract, but **no test fails without the pill fix**. The evidence for that fix is the before and after shots. I could not find which difference in the shot setup (one 1366x768 output, the 760 px probe window) triggers it.

## Confirmed or guess

- Hyprland's scale rule, the 0.25 floor and the auto (Recommended) rule are confirmed: `Monitor.cpp` and `Parser.cpp` at 11cbc6c5, the strings in `/usr/sbin/Hyprland` 0.57.2, and the nested runs above.
- One `hyprctl eval` with several `hl.monitor` calls lands as one layout with no transient overlap. Confirmed in the nested test by its overlap check right after the change. I did not read the compositor log for a transient overlap notice.
- A runtime rule keyed `desc:` matches only that display. This is confirmed for the saved file, through the awk emulation in `test_displays_desc.sh` and Hyprland's `--verify-config` parse. It is **a guess for a second real monitor**: the nested outputs have empty descriptions, so the nested runs fall back to port keys.
- In the pre-existing issue above, "un-turned at runtime" is **a guess**. It follows from `hl.monitor` without `transform` meaning transform 0. I did not run it in the nested compositor.
- Nothing of OpenAI's is involved.

## Could not do

- **Static tests refused.** `test_file_length`, `test_private_bus`, `test_nested_hyprland_quiet` and `test_translation_keys` were refused by the permission check when I tried them. I stopped there.
  - I checked the line caps by hand (above).
  - The new nested test wraps `tests/with-nested-hyprland.sh`, which already sets the ecosystem block. Every KWin run uses `dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf"`.
- **`test_translation_keys.sh` will fail** until the five keys above are added to `en_US.json`. I may not edit `translations/`.
- **No automated test for the pill sizing fix** (see Screenshots).
- **Probe shots are dark only.** The probe window's light `colors.json` did not take: `probe-light` came out dark. The light theme is covered by the `shellshot.sh` Settings shots instead.
- **Pre-existing issue in `rate`/`place` left as is**: the port-keyed apply without transform, described above.
- I did not touch the live session, `~/.config/hypr/monitors.lua` or the live `hyprctl`.
- I deleted these temp paths, all made by my own runs, one by one:
  - `/home/userx/.tmp/tmp.P0tN3hOIgh`: shellshot's work dir, which qs's shader cache refilled after its cleanup
  - `/home/userx/.tmp/tmp.tMv3fxeOsu`: kept by the failing base run
  - the scratch `K-place` folder
