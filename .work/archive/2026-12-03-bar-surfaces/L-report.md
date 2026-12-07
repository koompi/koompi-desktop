# L. The bar's popups are cut from the bar: report

Branch `worktree-agent-acaa7f9f5da80d6e5`, worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-acaa7f9f5da80d6e5`.
Base confirmed: `335d98a8b` (plan: jobs L, M, N), the parent of the first commit.

```
5e27e27ce tests: a bar popup is the bar's fill in its scheme, holds 4.5:1 and moves with the bar
b1dd06bcf bar: the workspace hint is a bar popup, not its own copy of the card
1aba9d6f1 bar: Update now and Check again are neutral plates in the bar's text
80f6c2775 bar: the bar's popups are cut from the bar, in its colours, with no shadow
4da1e5d20 bar: a popup on a left vertical bar clears it by a window's gap, as on the other three sides
```

`git diff --stat 335d98a8b..HEAD | tail -1`: ` 14 files changed, 847 insertions(+), 322 deletions(-)`

`git diff --name-only 335d98a8b..HEAD`: only owned files. None of the founder's nine files, nothing under `translations/`, and not `docs/navigation.md`.
```
dots/.config/quickshell/koompi/modules/koompi/bar/AgentUsagePopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/BatteryPopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/ClockWidgetPopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/ResourcesPopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/StyledPopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/StyledPopupHeaderRow.qml
dots/.config/quickshell/koompi/modules/koompi/bar/StyledPopupValueRow.qml
dots/.config/quickshell/koompi/modules/koompi/bar/UpdatesPopup.qml
dots/.config/quickshell/koompi/modules/koompi/bar/WorkspaceHelp.qml
dots/.config/quickshell/koompi/modules/koompi/verticalBar/VerticalMedia.qml
tests/test_bar_keys.sh
tests/test_bar_popup_surface.sh
tests/test_popup_clamp.sh
tests/test_workspace_help_onscreen.sh
```

## What changed and why

Paths below are under `dots/.config/quickshell/koompi/modules/koompi/`.

**StyledPopup is the bar's surface** (audit finding 1; the audit's file:lines checked and correct).
- `bar/StyledPopup.qml:111`: the layer is `quickshell:barMenu`, not `quickshell:popup`. The trap was real: `quickshell:popup` has `ignore_alpha 1`, so glass there is never blurred. barMenu blurs from 0.2 alpha and has `no_anim`, so the popup now animates itself. `test_bar_popup_surface.sh` checks that the rules.lua line is still there.
- `bar/StyledPopup.qml:138-146`: `BarCutFill` covers the card's band of screen (`cardTop` for a top, bottom or vertical bar). `:167` the card's colour is `cut.color`.
- `:168-170`: radius `rounding.small`, a 1 px edge in `scheme.separator`, no shadow. `StyledRectangularShadow`, the `QtQuick.Effects` import and the dead `popupBackgroundMargin` are gone.
- `:30-33`: the scheme is the bar's on this screen (`BarSurface.bars[screen].barScheme`). Where the screen has no horizontal bar, it is a `BarScheme` of the popup's own, which is the theme under the same names.
- `:57`: the scheme is on the popup window as `barScheme`, the name the bar window uses, so `StyledPopupHeaderRow.qml:11` and `StyledPopupValueRow.qml:12` read `QsWindow.window.barScheme` the way the bar's own widgets do.
- `:148-156`, `:171-172`, `:180-184`: the card comes in the way SysTrayList does, with the same numbers (`SysTrayList.qml:248`).
  - The glass is there at once, so no frame falls under the 0.2 blur floor.
  - The rows (`objectName: popupRows`) fade in on `elementMoveFast` from 0.975 scale.
  - Under Reduce Motion they only fade, in 100 ms.
- Rows:
  - Header in `fg`.
  - Value-row glyph and label in `subtext`.
  - Value in `fg`, right-aligned and filling the row, with `font.features: ({ "tnum": 1 })` so numbers that change do not jitter (`StyledPopupValueRow.qml:26-32`).
  - One spacing scale: `Appearance.spacing.small` inside a card, `spacing.large` between the Resources columns and the Agent usage sections. The card's padding is `spacing.normal`.
- The popups:
  - `ClockWidgetPopup.qml`: tasks are rows of their own, numbered in `subtext` with tabular figures, wrapping past two `osdWidth` (as the island's peek does). The old version was one string with typed numbers and leading spaces (audit improvement 7, first half). Strings are unchanged.
  - `ResourcesPopup.qml` and `AgentUsagePopup.qml`: flattened into aligned columns.
  - `BatteryPopup.qml`: spacing only.
  - `verticalBar/VerticalMedia.qml:71-94`: title in `fg`, artist on its own row in `subtext`.

**Left vertical bar gap** (`bar/StyledPopup.qml:96`, its own commit). On a left vertical bar the left margin was `verticalBarWidth` alone, so the card sat 4 px further from the bar than on the other three sides (56 against 52). It now uses `barEdgeOffset` like the others.

**Buttons** (finding 4, popup half).
- `bar/UpdatesPopup.qml:53-56`: Update now sits on `target.elementActive` with `target.fg` text.
- `bar/UpdatesPopup.qml:66-70`: Check again sits on `target.element` with `target.fg` text.
- `bar/WorkspaceHelp.qml:100-103`: Got it uses the same plate as Update now.
- Hover on the action is `StyledPopup.actionHover`, an `fg` veil at 0.24, one step denser than `elementActive` (`StyledPopup.qml:35`).
- I used `target.*` because DialogButton eases its own colours (a `Behavior`). Passing the drawn values would ease them twice. The test shows the plates and their text on the bar's progress (widest gap 0.004).
- Everything goes through properties the base already has. DialogButton and RippleButton are untouched.

**WorkspaceHelp** (finding 5; correct).
- `bar/WorkspaceHelp.qml` is now a `StyledPopup` with `hoverTarget: root.target` and `clickToShow: false`. It keeps its marker file, `dismissed`, its own `active`, `dismiss()`, and no keyboard focus.
- Its PanelWindow, layer `quickshell:workspaceHelp` (no rule in rules.lua named it), shadow, and copies of `barEdgeOffset` and the clamp are gone. It is placed and clamped by StyledPopup's code.
- Its title is now the shared header row, so the glyph is `pixelSize.large` (was `larger`) and the text DemiBold, the same as the other cards.

## Tests

I did not run the full suite. Each test was run through `heavy.sh` with `env -u HYPRLAND_INSTANCE_SIGNATURE`. Logs are in `/home/userx/.tmp/L-handoff/logs/`.

The final code was tested as two exports:
- Run 1, of `3b18a195b` (wip): its QML differs from HEAD only in four comments.
- Run 2, of `e05f32c10`: the same, with the surface test's entrance timing as in HEAD.

The test files are byte-identical to HEAD.

| test | final code | base `335d98a8b` (new and changed tests copied in) |
|---|---|---|
| test_bar_popup_surface.sh | `ok static ...` / `PROBE DONE 0` / `ok runtime ...`, 126 PASS, exit 0 | 116 FAIL, exit 1 |
| test_popup_clamp.sh | `ok   popups: start, middle and end targets inside the screen, the middle one centred, the card a window's gap off the bar, on a top, bottom, left and right bar`, exit 0 | `FAIL left vertical bar: the card clears the screen's edge by the bar and a window's gap, 56 px, want 52`, exit 1 |
| test_workspace_help_onscreen.sh | `ok`, exit 0 | `FAIL: WorkspaceHelp is not a StyledPopup; its placement is its own again`, exit 1 |
| test_bar_keys.sh | `ok   headless: 12 forced updates, badge beside the status cluster, popups inside the screen, clock popup over IPC, updates popup over clicks`, exit 0 | (only a comment changed) |
| test_update_now_runs.sh | `ok   Update now opened a floating wezterm window that ran 'koompi update', through the Lua dispatch`, exit 0 | (unchanged) |

Base failures of the surface test, in short:
- the static half names every theme token (`StyledPopup.qml:142 m3surfaceContainer`, `UpdatesPopup.qml:52-55 colPrimary*`, `WorkspaceHelp.qml:115-170`);
- 0 of 3 DialogButtons are on the scheme;
- no barMenu, cut.color, separator or barScheme;
- a shadow;
- WorkspaceHelp is its own copy;
- at runtime the card is `0.125 0.122 0.125 1.000` (opaque theme) against the bar's flipped glass, its text is the theme's `0.796 0.773 0.792`, and in each switch "0 cards and 0 texts switched".

One fix along the way:
- Run 1 timed the card's entrance from the IPC call, which includes building the window. Under Reduce Motion that gave 152 ms against a 116 ms budget.
- It is now timed from the card's first frame, and the call-to-card time is printed: 192 ms (26 ms after the call) and 85 ms under Reduce Motion (27 ms after the call).

## Motion

Proof one is the test: the real Bar in KWin with the clock and updates cards open, sampled every frame. It covers glass to solid, back, both tone flips, and both Reduce Motion cases.
- 17 of 17 values switched: the bar, 2 cards, their edges and 10 texts and plates.
- Every switch starts on the bar's frame 2 and lands on its frame 10 (frame 6 under Reduce Motion).
- The widest gap from the bar's progress is 0.004.
- At rest 207-209 ms after the switch (112 ms under Reduce Motion), against a budget of 200 (100) and one 16 ms frame.
- The cards' alpha stays at 0.300 or more throughout.

Proof two is the composited frames, from a nested Hyprland with the clock card and the hint open (`shots/frame-times.txt`, `shots/dark/{flip,solid,glass}-f*.png`). grim gives a frame every 50-95 ms.
- **Tone flip** (bright to dark wallpaper):
  - f0 (+15 ms) is light glass.
  - At f1 (+109 ms) the bar and the clock card are the same `#44494A`, and the texts are mid-fade together (`shots/flip-frames.png`: f0, f1, f2 stacked; the whole top band is one grey).
  - At f2 (+201 ms) the bar is `#212728` and the card `#1E2525`.
  - From f3 (+265 ms) both are `#1A2121`.
- **Glass to solid and back**: the composited cards lead the bar by about one display frame.
  - To solid: at +75 ms the bar is still `#1A2121` while the cards are `#171F1E` (0.21 of the way); at +157 ms the bar is 0.71 and the cards 0.93; both land by +250 ms.
  - Back to glass is the mirror: the cards are at 0.21 while the bar is still at 0.
  - The QML values are in lockstep (proof one), so this is two layer surfaces presenting on different compositor frames: the bar's large window commits a frame later.
  - The popup cannot change that while it is its own layer. GlobalMenuPopup and the tray list are built the same way, so a lead comparing them would see the same thing.
  - It is the only place where the composited result and the test differ.

## Shots

Shots are in `/home/userx/.tmp/L-handoff/shots/{dark,light}/`, from two nested Hyprland sessions of the branch's QML at 1280x720. Setup:
- the real `koompi-shelld` inside the nested session only, so the bar's glass and tone are real;
- `KOOMPI_UPDATES_FORCE=12`;
- flat bright (`#f4f4f2` to `#e2e4e8`) and dark (`#24282c` to `#121416`) wallpapers;
- the clock card opened with `ipc bar popup 3`;
- the other four cards pinned under dummy targets by a scratch-only probe (`shots/LProbe.qml`; not in the branch), with fake usage, battery and three to-dos, one of them Khmer.

Each mode has three rounds:
- (a) the hint and the clock;
- (b) resources and updates;
- (c) agent usage and battery.

Each round is shot over flipped glass, own glass and solid. There is also a German pass of the light rounds, the bottom bar, and left and right vertical bars. `hyprctl configerrors` was empty, and qs.qslog had no binding loop, TypeError or ReferenceError.

I read every shot in full. What I saw:
- **Fill**: every card is the bar's surface next to it, in all four cases and solid.
  - Dark mode over the bright wallpaper: flipped light glass with dark text.
  - Dark over dark: own dark glass.
  - Light over bright: own light glass.
  - Light over dark: flipped dark glass with light text.
  - Solid: the bar's solid.
  - No purple and no cream: the only colour left in any card is in the keycaps (below).
- **Edge**: a hairline in the scheme's separator, and no shadow.
- **Buttons**: Update now and Got it are a denser neutral plate than Check again, with the bar's text. There is no accent plate.
- **Layout**: values sit in one right-aligned column per card with tabular figures ("12.3 GB" over "18.5 GB" over "30.8 GB"; battery's "3h, 41m", "9.84W", "91%", "212"). The to-dos wrap under their own text, not under the number.
- **Khmer**: the to-do "ទិញទឹកដោះគោ និងនំប៉័ង" renders whole, with no clipping of the above- and below-base marks, in every shot. Wrapping was checked on the long English to-do, which breaks under its text.
- **German**: "Verwendet", "Gesamt", "Zeit bis leer", "Entladung" and "Aufgaben:" widen their cards without clipping.
  - The hint's strings and some battery labels ("Health", "Charge cycles") are not in de_DE.json. That is translation work, not layout.
- **Placement**:
  - Bottom bar: the cards sit 6 px above it, clamped at the right edge.
  - Left vertical bar: the cards' left edge is 6 px off the bar (46 to 52).
  - Right vertical bar: the same on the right.

Contrast on the composited pixels: `shots/measure.py` and `shots/measure.txt`. Each word is measured against the ground around it. Least per card:

| case | hint | clock | resources | updates (Update now / Check again plate) | agent | battery |
|---|---|---|---|---|---|---|
| dark, flipped glass | 7.79 | 6.00 | 8.60 | 11.26 / 13.69 | 7.47 | 8.30 |
| dark, own glass | 7.86 | 6.99 | 8.43 | 7.86 / 10.13 | 7.92 | 8.43 |
| dark, solid | 9.60 | 7.73 | 9.94 | 9.60 / 11.97 | 9.73 | 9.94 |
| light, own glass | 8.01 | 6.09 | 8.84 | 10.78 / 13.11 | 7.14 | 8.53 |
| light, flipped glass | 8.73 | 7.52 | 9.11 | 9.27 / 11.95 | 8.99 | 9.11 |
| light, solid | 7.38 | 5.49 | 7.74 | 9.66 / 11.74 | 7.74 | 7.71 |
| bottom / vertical-left | - | 7.48 / 7.73 | - / 9.99 | - | - | - |

- The least in each clock card is the thin subtext digit "1", which is anti-aliased.
- The "faint" entries in measure.txt are the full stop after a task number (2 px wide) and the button plates' edges, not text.
- The agent card over the desktop clock widget, where the glass blurs the widget and not the wallpaper, still reads 7.14 or more.

## Strings

- None added, none orphaned. Every string is reused verbatim ("To Do:", "No pending tasks", "... and %1 more", the hint's five strings, "Update now", "Check again", "Checking...", "Got it").
- The clock popup's `formattedTime` and `getUpcomingTodos` are gone; nothing outside the file read them.
- "RAM", "Swap" and "CPU" in ResourcesPopup are untranslated, as they were before (audit improvement 6; not mine).

## For the lead: edits outside my files

**1. KeyboardKey text colour** (`modules/common/widgets/KeyboardKey.qml`, not mine). The hint's keycaps are the one theme patch left.
- KeyboardKey has no text colour: its text is StyledText's default `m3onBackground`.
- Its face is drawn over a rectangle filled with `borderColor`, so a translucent scheme face would show the border colour through it.
- Today the keycap is the theme's pair everywhere: a dark cap on the flipped light card in dark mode, a light cap on the flipped dark card in light mode. It is legible but does not turn with the bar.
- The smallest edit, with defaults unchanged:
```
     property color keyColor: Appearance.m3colors.m3surfaceContainerLow
+    property color textColor: Appearance.m3colors.m3onBackground
 ...
         StyledText {
             id: keyText
+            color: root.textColor
```
- Then in `WorkspaceHelp.qml`, on both `KeyboardKey`s, a flat scheme key:
```
                 key: root.superKey            // and Translation.tr("Page Down")
+                borderColor: root.scheme.element
+                keyColor: "transparent"
+                textColor: root.scheme.fg
```
- That loses the cap's 2 px bottom lip, which is drawn as the same underlay. Keeping the lip on glass needs KeyboardKey to draw its edge as a stroke and the lip as its own rectangle, which is a design call for whoever owns KeyboardKey.

**2. VerticalMedia's ring and glyph** (audit finding 7, `verticalBar/VerticalMedia.qml:53,66`). I own the file, but finding 7 is M's.
- The vertical bar has no scheme of its own (it is not in `BarSurface.bars`), so the colour M picks for `verticalBar/Resource.qml` and `BatteryIndicator.qml` should decide these two lines too.
- I left them as they were so the two jobs do not pick different answers. If M uses a local `BarScheme {}`, the same edit here is `colOnSecondaryContainer` to `scheme.fg` on line 53 and `m3onSecondaryContainer` to `scheme.fg` on line 66.

**3. docs/navigation.md** (read-only for me). Suggested sentences after line 101 ("A bar popup hangs under the widget ..."):

> A bar popup is cut from the bar as its menus are: a `quickshell:barMenu` layer in the bar's fill for the band of screen it covers (`BarCutFill`), in the bar's scheme, with a hairline in the scheme's separator and no shadow. Its text is the scheme's main and quieter text, its buttons are neutral plates (the action the denser), never the accent, and it clears the bar by a tiled window's gap on all four sides. The first-run workspace hint is one of them.

And in Motion, after "Anything else under the bar ... appears in place (Hyprland's popin).":

> A bar popup is not animated by Hyprland (`no_anim` on `quickshell:barMenu`): it comes in as the tray list does, its glass at once so nothing under the blur's 0.2 floor shows, its rows fading in on `elementMoveFast` from 97.5% scale, and under Reduce Motion the fade alone.

## Notes

- **Vertical bar fill**: with no horizontal bar on the screen, BarCutFill falls back to `colBarBackground`, but the vertical bar paints `colLayer0`. Its popups are therefore the bar's solid colour, slightly greener than the vertical bar beside them (`shots/dark/dark-vertical-*.png`). The audit leaves the vertical bar off the scheme (finding 11), so I left it.
- **A pre-existing warning** in my file: `StyledPopup.qml:46-50`'s `Connections { function onClicked }` warns at load ("no signal of the target matches"), because `hoverTarget` is typed `Item`. It was there before (base line 40) and behaves correctly. I did not touch it.
- **The island's tab** (B's) shows under the bar's centre in every shot. The hint card, hung from the workspaces widget at the same x, covers its lower half on the first run.
- **The audit**: findings 1 and 5 are correct as written. The six popups it lists are the five StyledPopups on the bar plus VerticalMedia's peek. Improvement 7's first half (the to-dos as one typed string) is done; its second half (the clock's hover doing nothing with the island on) is not.
- **OpenAI**: nothing in this job touches a model, a sign-in or an OpenAI endpoint. No confirmed-or-guess lines apply.

## What I could not do

- **The hint's keycaps**: still the theme's pair. This needs the KeyboardKey edit above, in a file I do not own.
- **VerticalMedia's ring and glyph** (finding 7): left for M's choice, as above.
- **VerticalMedia's peek**: not shot, because there is no media player in the nested session. It is held by the static scan only (no theme colour, text and glyph coloured from the popup's scheme).
- **Glass to solid in the composited frames**: the cards lead the bar by about one display frame. The QML values are in lockstep. The cause is the two layers presenting on different frames, which the popup cannot fix as its own layer.

## Follow-up: the flaky entrance line (lead, after landing)

The lead reported `open the clock's card: the rows are in N ms after the card's first frame` at 219 and 218 (fail) against 206 and 201 (pass).

**Where the extra came from.** I traced 16 entrances frame by frame (`logs/entrance/trace-*.log`): wall time, the animation driver's time, the window shown or hidden, the fade's value, opacity and scale.
- The fade is the same every time. Its first moving sample is one frame into the curve (0.19-0.20; 0.39-0.41 under Reduce Motion), and it follows the same curve to rest.
- The extra 30-45 ms in the failing runs came before the fade. The loader can hand over the window inside the IPC call's own frame, while it is still hidden. The shell is then blocked for 30-48 ms building and showing it (one sample has a 43-48 ms frame time). The fade moves on the frame after the window is shown.
- The old measurement started at the handover sample, so it counted that block as fade time. Example (trace-1, "again 3"):

  | ms after call | fade value |
  |---|---|
  | 5 | 0 |
  | 6 | 0 |
  | 54 (after a 48 ms frame) | 0.191 |
  | 71 | 0.397 |
  | ... | ... |
  | 231 | 1.000 |

- Nothing in the card starts late. No frame of the window can be drawn while the shell is blocked.

**Fix, test only** (`tests/test_bar_popup_surface.sh`, commit `d9097a19b`):
- The fade's start is read off its first moving sample, back along `elementMoveFast`'s bezier (`fadeTime`).
- The allowance is two frames. A new animation's first update can include time from before it started: one run put the start 9 ms before the handover, and an earlier run 15 ms before the IPC call. The last sample can also be a frame late.
- A new check covers the other half. Once the window is shown, the frames at opacity 0 before the fade moves must add up to 1.5 frames at most, not counting a gap longer than 1.5 frames (the shell blocked). A held-back fade still fails, and the check prints its samples when it does.
- The first version of that check counted from the handover, not from the window being shown. It flaked once in five (39 ms), so it now keys on the window being shown.

**Five runs alone through heavy.sh, on `d9097a19b`'s tree** (`logs/entrance/final-run-*.log`): all five exit 0 with `PROBE DONE 0`.

| run | entrance (ms) | Reduce Motion (ms) |
|---|---|---|
| 1 | 192 | 96 |
| 2 | 193 | 97 |
| 3 | 193 | 97 |
| 4 | 192 | 97 |
| 5 | 193 | 96 |

The budgets are 232 ms for the entrance and 132 ms under Reduce Motion. The fade moved 0-23 ms after the window was shown. Sample lines:
- `1 hidden 0.00, 34 0.00, 51 0.19`
- `2 0.00, 24 0.20`
