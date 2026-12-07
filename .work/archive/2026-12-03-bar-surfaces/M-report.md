# Job M: the bar's menus, toggled buttons and graphics in the bar's scheme

Branch `worktree-agent-a6f4a9b520aa908f4`, on base `335d98a8b` (confirmed with `git log --oneline -1` before starting).
Scope: audit findings 3, 6, 7, 8 and the two tip fixes of 2 (J2), `.work/reports/audit-bar-hung.md`.

## Commits

```
1cacedaf6 bar: the tray menu and the bar's menus are cut from the bar's fill
31ecdc973 bar: open buttons and graphics in the bar's scheme
```

`git diff --stat 335d98a8b..HEAD`: 24 files changed, 839 insertions(+), 143 deletions(-). Only owned files; none of the
founder's nine, nothing under `translations/` or `docs/`.

## What changed, by finding

Paths under `dots/.config/quickshell/koompi/modules/koompi/`.

### Finding 3: the tray menu is the tray list's surface (commit 1)

- `bar/SysTrayMenu.qml:17-26`: takes `scheme` and `fill` from its opener. Its glass is the opener's fill at `tint`: the
  least tint at which its faintest text (`inactive`) keeps 4.5:1 over white under light text or black under dark
  (`BarScheme.tintOver`), never under the fill's own alpha. The audit's "the glass should hold" is wrong for this
  menu: it is an xdg popup, which Hyprland blurs through the window under it, not from the wallpaper, so it must hold
  over any window. Each tone's need is blended on `scheme.tone`, so the tint moves with the bar's own turn.
- `bar/SysTrayMenu.qml:80` (`trayMenuGlass`): `rounding.small` with the bar menus' hairline and no shadow. The
  `colLayer0` card, the window corner, the `StyledRectangularShadow` and the dead `popupBackgroundMargin` are gone.
- `bar/SysTrayMenu.qml:135-136`: entries hover and press on the scheme's `target.hover`/`target.pressed`.
  `:235` (`trayMenuRule`): the rule under Pin is the scheme's `separator`, and shows only when Pin does.
  Pin and Back labels are `smallie` in `fg`.
- `bar/SysTrayMenuEntry.qml`: text, glyphs and check and radio marks from the scheme. The radio is now a
  `MaterialSymbol`, so it carries no theme colour.
- `bar/SysTrayList.qml:33-40`: the list takes `BarCutFill` in place of its own copy of the bar's fill, so it fades with
  the bar when the bar turns tone. It hands `scheme` and `fill` to the menu at `:196-197`.
- `bar/SysTrayItem.qml:82-83`: a tray icon on the bar opens the same menu with the bar's scheme and surface.

### Finding 6: the global menu selects with `elementActive` (commit 1)

- `bar/GlobalMenuEntry.qml:24`: `selectionColor: scheme.elementActive`, in place of the hard-coded green. The text
  stays `fg`/`subtext` on it. `:38` names the plate `globalMenuSelection`.
- `bar/GlobalMenuPopup.qml:36-43`: `BarCutFill` in place of its copy of the same fill code. It behaves the same, and
  the menu now fades with the bar.

### Finding 7: toggled bar buttons mark "on" in the scheme (commit 2)

- `bar/BarPanelButton.qml:29-33`, `bar/UpdateBadge.qml:37-41`, `bar/AssistantButton.qml:32-36`: toggled is
  `target.elementActive`, toggled hover is `target.pressed`, and the resting colour is the same ink at alpha 0. Opening
  a panel then fades only the plate's alpha, not from clear black. The text stays the bar's `fg`
  (`BarPanelButton.qml:20`). Before this, the plate was `colSecondaryContainer` with `m3onSecondaryContainer` text.
- `bar/BarContent.qml:358` (the clock) is `root.scheme.fg`. `verticalBar/VerticalBarContent.qml:148` is
  `clockButton.colText`, the button's own text colour. Neither keeps the `m3onSecondaryContainer` swap.
- `bar/AssistantButton.qml`: the news dot is the `accent`, ringed 1 px in `worstCase`. The glyph is `fg`.

### Finding 8: graphics take the accent and error pair (commit 2)

- `bar/Media.qml:27-56`: the wave is the `accent` at `waveAlpha`, the densest step up to the strip's old 0.55 that
  keeps the title over it at 4.5:1. It is measured over the faintest ground the glass may settle on: the grey where
  `inactive` is exactly 4.5:1. The ring (`:96-101`) and the glyph are `fg`.
- `bar/Resource.qml:39`, `verticalBar/Resource.qml:29`: a resource past its warning rings in `error`. Below it, the
  ring is `fg`.
- `bar/BatteryIndicator.qml:20-41`, `verticalBar/BatteryIndicator.qml:20-37`: low battery and not charging (`warns`)
  shows its own glyph, `battery_android_alert`, in `error`. The percent stays `fg`, so the state does not rest on colour
  alone.
- `bar/ModeIndicators.qml:108`: recording is `error`. `:160-161`: dictation is `speech_to_text` in `error`, so it is no
  longer the same `mic` glyph as the microphone-in-use light.
- `bar/Pomodoro.qml:27-92`: one `lit` progress on the effects role drives the ring and glyph colour
  (`phaseColor = mix(accent, inactive, lit)`) and the time (`mix(fg, inactive, lit)`). The track is `elementActive`.
  Focus and break are told apart by the glyph, as before.

### J2: the tips open away from their row and the bar (commit 1)

- `bar/SysTrayListRow.qml:21,166-169`: one row-level tip (`rowTip`) for Pin and Menu opens `tipEdges`, which is Right
  by default. `bar/SysTrayList.qml:271` sets it to Left for a vertical bar at the screen's right end. It opens past
  the list's far side and never over the next row. The audit asked for `Edges.Left`, but on a top bar that opens over
  the row's own icon and name, so Right is the edge that opens away.
- `bar/ScrollHint.qml:39-42`: the tip opens away from the bar: on a vertical bar Left or Right by the bar's side, on a
  horizontal bar Top or Bottom.

## What a warning and an error look like, per case, measured

Default palettes. The ground is the faintest the bar can show: the solid bar's worst case, or on glass the grey where
`inactive` is just 4.5:1, which is the least tint `tintOver` leaves. Taken from `head-widgets.log`.

| case | warning (resource) / error (low battery, recording, dictation) | accent (running pomodoro) | text on an open button | title on media's wave |
|---|---|---|---|---|
| dark solid | `#ffb4ab` 7.24:1 | `#cbc4cb` 7.19:1 | 6.18:1 | 5.42:1 (wave 0.25) |
| dark glass | `#ffb4ab` 5.88:1 | 5.85:1 | 5.17:1 | 4.64:1 (0.25) |
| dark flipped | `#8a6661` 3.33:1 (battery 3.32) | 3.32:1 | 8.60:1 | 6.44:1 (0.55) |
| light solid | `#ba1a1a` 4.85:1 | 4.85:1 | 9.41:1 | 5.95:1 (0.55) |
| light glass | `#ba1a1a` 3.96:1 | 3.96:1 | 7.77:1 | 5.28:1 (0.55) |
| light flipped | `#cb5c5b` **2.42:1, short** | `#807a85` **2.34:1, short** | 5.72:1 | 5.48:1 (0.55) |

Every text reaches 4.5:1, and every graphic reaches 3:1 except in light flipped.

**Light flipped falls short, and the fix is in a read-only file.** `BarScheme.other` passes its accent and error
through `legible()` against opaque glass, so on the faintest glass of the other tone they reach about 2.4:1. The test
logs these as `SHORT ..., BarScheme.other` and does not fail on them, so the lead can see them. The exact edit for
`bar/BarScheme.qml` (in `other`):

```qml
accent: scheme.graphic(scheme.legible(Appearance.colors.colPrimary, ink, glass), ink),
error: scheme.graphic(scheme.legible(Appearance.colors.colError, ink, glass), ink),
```

and add to the root:

```qml
// the least further step toward ink at which a graphic keeps 3:1 on the faintest ground the other tone's
// glass may settle on: a grey where its inactive text is just 4.5:1, the least tint tintOver leaves
function graphic(c: color, towards: color): color {
    const li = scheme.luminance(scheme.other.inactive);
    const y = Math.max(0, Appearance.m3colors.darkmode ? (li + 0.05) * 4.5 - 0.05 : (li + 0.05) / 4.5 - 0.05);
    const v = y <= 0.0031308 ? y * 12.92 : 1.055 * Math.pow(y, 1 / 2.4) - 0.055;
    for (let step = 0; step <= 20; step++) {
        const mixed = ColorUtils.mix(towards, c, step / 20);
        if (scheme.contrast(mixed, Qt.rgba(v, v, v, 1)) >= 3)
            return mixed;
    }
    return towards;
}
```

Modelled: light flipped accent `#97929b` 3.22:1 and error `#d37a79` 3.18:1 (4/20 toward ink). Dark flipped is
unchanged. Once that lands, the `SHORT` branch of `graphic()` in `tests/test_bar_widgets_scheme.sh` should become a
`FAIL`, a one-word change.

**The recording light's pulse.** `bar/ModeIndicators.qml:82-86` (unchanged, from before this job) pulses the recording
light's opacity between 1 and 0.35 over 1.4 s. At the trough it is 2.18:1 in dark solid and 1.78:1 in light solid. It
stays at 3:1 down to 0.5 and 0.65 alpha. Its peak passes, and Reduce Motion holds it at full. I left it alone because
it is a deliberate design ("a light that does not move reads as an icon"). If the lead wants 3:1 throughout, raise
the trough to about 0.65, which holds in the solid cases, though not in light glass or flipped, or compute it per
scheme.

## Tests

Every run went through `.work/tools/heavy.sh` with `env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1`, from snapshot
trees in the scratchpad: `base` (a `git archive` of `335d98a8b` plus the new tests) and `head` (the worktree,
`diff -rq` identical for `dots/.config/quickshell` and `tests`). `test_file_length.sh` ran on the worktree. Logs are in
`/home/userx/.tmp/M-handoff/runs/`.

### Old code, new tests: each fails

- `base-tray` (`test_tray_one_button.sh` on 335d98a8b): exit 1.
  `FAIL list: the pin and menu tips open beside their row ...: no tip`; `FAIL dark|dark flipped|light|light flipped:
  the app's menu opens beside the list, the bar's glass`; `FAIL tone flipped: the list's glass fades on the bar's role,
  0 frames`; `FAIL tone flipped: the menu's glass is the list's on every frame: 0.965/0.000@0.000 ...`; the same for
  `tone back, Reduce Motion`.
- `base-glass` (`test_bar_menu_glass.sh`): exit 1. `FAIL glass|flipped: a selected entry sits on the bar's veil ...: no
  plate` and `its text stays the bar's, 21.00:1 on the selection`, which is the old white on green.
- `base-widgets` (`test_bar_widgets_scheme.sh`, first version): exit 1. The static check named every owned file. The
  probe found `#4d4b4d #ece6e9` in place of the veil on an open button, and the `mic` glyph for dictation. This run
  then stopped on a fixture bug (`grabToImage` on a window's `contentItem`), which I fixed. The fixed test's run on
  old code is batch 2 below.
- `base-widgets2` (`test_bar_widgets_scheme.sh`, fixed, on 335d98a8b): exit 1, `PROBE DONE 44`.
  - The static checks name every owned file, for example
    `FAIL: modules/koompi/bar/ModeIndicators.qml draws in a theme colour, not the bar's: 108:        iconColor: Appearance.m3colors.m3error`,
    `FAIL: the tray menu is still a card: a shadow or colLayer0`, and `FAIL: BarPanelButton.qml is not drawn on the
    bar's veil while its panel is open`.
  - The probe finds the theme plate on an open button in every case (`#4d4b4d #ece6e9` dark, `#e8dee8 #211a22` light),
    and the `mic` glyph for dictation.
  - Recording on a flipped bar measures `1.12:1` in dark and `1.51:1` in light.
  - The scroll hint's tips do not open away from the bar: `[false,false,false,false]`.
  - Proof one for the plate: the old plate fades in from clear black,
    `FAIL open: only its alpha moves, its ink is the veil's throughout: #000000 #2f2d2f #5b585b ... #e8dee8`, and the
    same with Reduce Motion.
  - Media, resources, battery and pomodoro fail as `TypeError: Cannot read property ... of null`. The old files have
    none of the named items the probe reads, so the pomodoro's frames read `none`.
  - Its own shots, `runs/base-widgets-shots2/bar-*.png`, show the old bar next to the new one. In dark flipped the
    clock sits on a dark theme plate on the light bar, and the salmon error and the media glyph almost vanish. In
    light flipped the clock sits on a pale plate on the dark bar, and the deep red reads poorly.

### The change: all pass

| test | exit | tail |
|---|---|---|
| `test_bar_widgets_scheme.sh` (new) | 0 (8 s) | `ok   bar widgets: the bar's veil and text on open buttons, the accent and error pair on its graphics, 3:1 and 4.5:1 on its faintest ground, one progress for every switch` |
| `test_tray_one_button.sh` | 0 (30 s) | `ok   tray: the bar shows Fcitx and one button; the list names the five in their own colours; rows activate, open menus, pin and unpin; keys; attention dot clear of the chevron, which is the bell's width; no button with nothing to list; motion on the bar's role` |
| `test_bar_menu_glass.sh` | 0 (11 s) | `ok   bar menus: cut from the bar's glass, own tone or flipped, and the same on screen over a white window; denser over a brighter band, solid under a solid bar; flush under the title, submenus beside and turned at the ed[ge]` |
| `test_bar_contrast.sh` | 0 (4 s) | `ok   contrast: every bar text colour reaches 4.5:1 in dark and light, solid and glass; the accent and error pairs in both tones` |
| `test_bar_tone_fade.sh` | 0 (12 s) | `ok   tone fade: glass to solid, back, and a tone flip move every colour of the bar on one progress, inside 200 ms (100 with Reduce Motion), the surface at 0.2 alpha or more` |
| `test_bar_wiring.sh` | 0 (6 s) | `ok   headless: modes, update glyph, Control Center glyph, bell, clock in order; clicks wired; dot on the bell, no count; battery percent` |
| `test_bar_status_clickable.sh` | 0 (0 s, static) | `ok   the right panel opens on the page the glyph asked for` |
| `test_assistant_window.sh` | 0 (33 s) | `ok   assistant window: the full chat, its keys and its approval card, without the network` |
| `test_bar_keys.sh` | 0 (17 s) | `ok   headless: 12 forced updates, badge beside the status cluster, popups inside the screen, clock popup over IPC, updates popup over clicks` |
| `test_island_day.sh` | 0 (20 s) | `ok   island day: tasks in order, tick and add, focus by argument, weather off, tiles by key, event days, Space starts the timer, one peek and the notification, nothing fetched` |
| `test_motion.sh` | 0 (31 s) | `ok   probe: every role inside the budget, Reduce Motion collapses spatial roles, ...` |
| `test_island_media.sh` | 0 (41 s) | `ok   island media: Now Playing on toggle, ...` |
| `test_island_shell.sh` | 0 (14 s) | `ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists` |
| `test_private_bus.sh` | 0 (1 s) | `ok   bus: tests/private-bus.conf activates nothing but the bus itself` |
| `test_nested_hyprland_quiet.sh` | 0 (1 s) | `ok   static: every nested Hyprland in tests/ has update news off` |
| `test_translation_keys.sh` | 0 (0 s) | `ok: every Translation.tr literal has an en_US.json key` |
| `test_file_length.sh` (worktree) | 0 (4 s) | `ok: 1058 files under cap, 29 allow-listed and not grown` |
| `test_tray_icon_tint.sh` | 0 (5 s) | `ok   headless: glyphs take the ink, pictures keep two levels on a dark bar and a light one` |
| `test_bar_surface.sh` | 0 (11 s) | `ok   bar surface: two bars in the registry and out again; the runtime file's shape, pid, changes, atomic writes and removal; the layer rules` |

The affected set is every test that names one of the changed files or their objects. I took it from a grep of
`tests/` for the changed files, the `bar/` and `verticalBar/` folders and the changed symbols. I did not run the full
suite, which the dispatch leaves to the lead.

None of the head runs' qs.log files has TypeError, ReferenceError, Binding loop, Cannot assign, "is not a type" or
"module not installed". At teardown, base and head both log
`@services/BarSurface.qml[54:5]: Unable to assign [undefined] to QString`. It is older than this job: it comes from the
register call in job B's service, and the error grep does not match it.

### Motion

Proof one is a frame-sampled test that fails on old code; proof two is the nested harness's frame sequence. Both use
the probes above, inside nested headless KWin.

- **Tray menu across a turn of tone** (`test_tray_one_button.sh`, `toneFade`). On old code, the list moves on 0 frames
  and the menu does not follow it (`0.965/0.000@0.000` on every frame). With the change, the list fades on 12 frames of
  16 ms (192 ms), or 6 frames (96 ms) with Reduce Motion. Its glass and names land within one frame of each other. The
  menu's rgb equals the list's on every frame. The menu's tint goes from 0.800 to 0.850, with a largest step of 0.010
  per frame (0.020 with Reduce Motion), and never drops below 0.2.
- **An open panel's plate** (`test_bar_widgets_scheme.sh`, `plate`). It fades in on 12 frames of 17 ms, or 6 with
  Reduce Motion. Only its alpha moves, 0 to 0.161; its ink stays `#f2f5f3` and the text does not move.
- **A pomodoro starting** (`tomato`). Ring, glyph and time move on one progress on every frame: 10 frames, or 5 with
  Reduce Motion.
- There is no `Behavior` on a scheme colour (`test_tray_one_button.sh`'s source check). The Pomodoro's `Behavior` is on
  a plain `real`.

## Screenshots looked at

- `runs/widgets-shots/bar-{dark,light}-{solid,glass,flipped}.png`: the fixture bar in all six cases. The clock button
  sits on its veil, and the resource rings, the battery and the recording and dictation lights are in the error colour.
  The dark error is a salmon, plain on every ground; the light error is a deep red. In light flipped (a dark glass) the
  red is visibly dimmer, matching the 2.42:1 above. In three shots the recording light is caught mid-pulse.
- `runs/tray-shots/menu-{dark,dark-flipped,light,light-flipped}.png`: the app's menu beside the list, in the same glass
  a step denser, with rounding.small, a hairline and no shadow. Pin and "Open Easy Effects" are in the bar's text with
  the separator between them. The Khmer row (កម្មវិធីសិក្សា) renders whole in every case.
- `runs/menu-shots/select-{glass,flipped}.png`, `own.png`, `flipped.png`: the global menu's selected entry is the bar's
  veil, text unchanged. Flipped shows the hairline at the bottom corners; that is the existing border, not this job's.

## Not done, and why

- **No shots or frame sequence from a real nested Hyprland shell.** Running `/home/userx/.tmp/M-handoff/shots.sh` (a
  nested Hyprland with the shell and hyprshot under heavy.sh, on a private bus and runtime dir) was refused by the
  permission classifier. Per AGENTS.md I stopped and did not route around it. The headless KWin probes above cover the
  same colours and frames, but nothing here proves the live desktop.
- **Light flipped graphics at 3:1**: needs the `BarScheme.qml` edit above, which is read-only for this job.
- **The vertical bar has no scheme of its own.** Only `bar/Bar.qml:124` calls `BarSurface.register`. On a vertical bar
  the tray list and menu fall back to the theme tone's `BarScheme` and `colBarBackground` (`BarCutFill`). That is in
  their scheme and acceptable as the audit says, but it is not the bar's own glass. Fixing it is a change to
  `verticalBar/VerticalBar.qml`, which this job does not own.
- **`verticalBar/VerticalMedia.qml`** still uses `colOnSecondaryContainer`, `m3onSecondaryContainer` and
  `colOnSurfaceVariant`. This job does not own it; it is a follow-up for the vertical bar.

## For the lead to apply (read-only for me)

`docs/manual/05-the-strip-along-the-top.md`:

- line 51: "a red microphone while dictation is listening" becomes "a red microphone beside lines of text while
  dictation is listening".
- line 55: "the battery, as a glyph with its percentage beside it, on a laptop" becomes "the battery, as a glyph with
  its percentage beside it, on a laptop; when it runs low the glyph turns red with an exclamation mark".

`docs/navigation.md`, after the paragraph that ends "a submenu opens beside its entry and turns to the left of it
where the screen ends.":

> The tray's app menu is cut from the tray list it hangs from: the same glass in the bar's colours, the bar menus'
> corner and hairline, no shadow. It is an xdg popup, which Hyprland blurs through the window under it, so its tint is
> the least that keeps its faintest text at 4.5:1 over white under light text or black under dark, never under the
> list's own. A selected entry in any bar menu sits on the bar's veil (`elementActive`), as the tray list's rows do,
> and keeps the bar's text. The tray list's Pin and Menu tips open beside their row, past the list's far side; a
> scroll hint's tip opens away from the bar.

and after "Text on the bar reaches 4.5:1 against the bar over the worst wallpaper pixel ...":

> A button whose panel is open sits on the bar's veil under the bar's own text. The bar's graphics take its accent and
> error: media's wave and a running pomodoro the accent, a resource past its warning, low battery, recording and
> dictation the error. Low battery and dictation also have their own glyphs, so neither rests on colour. Each graphic
> reaches 3:1 on the faintest ground the bar may show (`tests/test_bar_widgets_scheme.sh`), except the flipped tone in
> light mode until `BarScheme.other` steps its accent and error toward the ink.

## Decisions

- Toggled hover is `target.pressed`, one step denser than the veil, so a hovered open button still shows a change.
- Plates fade in from a clear plate of their own ink, so only their alpha moves.
- The Pomodoro's track is `elementActive`, so the ring reads on every ground.
- The tray menu's labels are `smallie`. The rule shows only under Pin.
- The menu's tint is blended across a turn on `scheme.tone`, so it does not jump on the turn's first frame.

## Strings, config, network

No strings added or orphaned, so `translations/` is untouched. No config keys. No request to OpenAI or any model
endpoint, and no sign-in.

## Cleanup

The four base runs that failed kept their work dirs. I deleted each one by the exact path the run printed:
`/home/userx/.tmp/tmp.bYhaKL2Ijd`, `/home/userx/.tmp/tmp.gPLn9VVUYz`, `/home/userx/.tmp/tmp.JpJRG1k3rO` and
`/home/userx/.tmp/tmp.jnOFJwmGp6`. The screenshots and logs stay in `/home/userx/.tmp/M-handoff/runs/` for the lead.
The scratch trees are in this session's scratchpad.
