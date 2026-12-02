# N03: the peek replaces the on-screen display

Design: `docs/design/island-2026-11.md` sections 4.3, 4.8 and the on-screen display rows of 6 and 7. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 2. Depends on: N01 merged. Runs beside N04 (QML) and N05 (Rust); no shared file.

## Goal

Volume, brightness, night-light gamma, the volume protection warning and `koompi osd` messages draw in the island's peek. The old on-screen display module is deleted. Nothing a user or a script does today stops working.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- `modules/koompi/island/peek/**` (N01 created `PeekHost.qml` and `PeekRow.qml`)
- delete `modules/koompi/onScreenDisplay/**`
- `panelFamilies/KoompiFamily.qml`: remove the on-screen display import and loader
- `modules/settings/interface/OsdSection.qml`: wording only, if the label is now wrong

Elsewhere:

- `dots/.local/bin/koompi-osd`: the header comment that names the old file
- `tests/test_osd_cli.sh`, new `tests/test_island_peek.sh`

Not yours: `GlobalStates.qml` (keep `osdVolumeOpen` and `osdBrightnessOpen`; the waffle family's `WaffleOSD.qml`, `BarContent.qml`, `VerticalBarContent.qml` and `ScreenCorners.qml` use them), `Config.qml` (`osd.timeout` stays, waffle reads it too), anything under `modules/waffle/`, `island/Island.qml`. If the peek cannot be driven without a change to `Island.qml`, stop and report what is missing.

## Lead's corrections (2026-11-30, read these first; they override the text below)

- Read the contract's section "The island as N01 built it". The peek sources, the `osd` and `osdVolume` IPC targets and the two shortcuts go **inside `peek/PeekHost.qml`** (a `Scope` built with the island's Scope, which `KoompiFamily.qml` always loads). A source calls `root.island.peek(spec)`; `osd hide` calls `cancel()`.
- **Peeks outlive `island.enable`.** The design's config row now says: off means no chips, no open island and `Super+M` does nothing, but peeks still show, because they replace the on-screen display. Today `Island.peek` returns when `allowed` (enable and not locked) is false, and the window is not built either. You may edit `island/Island.qml` for this one change and nothing else: a peek needs only "not locked"; opening, chips and keys keep needing `enable`. Add a case to `test_island_peek.sh`: with `island.enable` false, `osd show` gives `state` `peek`, and `island open` still does nothing. `test_island_shell.sh` must stay green.
- `PeekHost.show` copies five known keys and drops the rest. To carry the warning's colours (or a muted flag), add a key there and in `PeekRow.qml`; both are yours.
- `.work/tools/kwinshot.py` now reads QImage format 16; you do not need a scratch copy.

## Evidence (at `6e2a427cd`)

- `onScreenDisplay/OnScreenDisplay.qml`: listens to `Brightness.onBrightnessChanged`, `Hyprsunset.onGammaChangeAttempt`, `Audio.sink.audio` volume and mute, `Audio.onSinkProtectionTriggered`; shows for `osd.timeout` or the message's own duration; draws top centre under the bar on the focused screen, Overlay layer; hides when the pointer enters it.
- IPC targets `osd` (`show(icon, message, progress, duration)`, `hide()`) and `osdVolume` (`trigger`, `hide`, `toggle`); shortcuts `osdVolumeTrigger`, `osdVolumeHide`.
- The bar sets `GlobalStates.osdBrightnessOpen = false` and `osdVolumeOpen = false` when the pointer leaves a scroll strip.
- `dots/.local/bin/koompi-osd` and `koompi osd` (`cli/src/main.zig:28`) call the `osd` target. `tests/test_osd_cli.sh` covers the CLI.

## Do

1. A peek source component under `island/peek/`, always built with the island's Scope, holding the four `Connections` above. Each change calls `Island.peek(...)` with the right row:
   - volume: the speaker icon for the level or mute, the percent, a bar;
   - brightness and gamma: icon, percent, bar;
   - protection: the warning text in `m3error` on `m3onError`, as today;
   - message: the caller's icon, text and optional bar.
2. Build the rows from `PeekRow.qml`. Where the old `OsdValueIndicator.qml` drew something the row lacks (the muted state, the value's number), add it to the row; do not carry the old files over under new names.
3. Move the `osd` and `osdVolume` IPC targets and the two shortcuts here, same names, same arguments, same return values. `koompi-osd` must work unchanged.
4. Keep `GlobalStates.osdVolumeOpen` true exactly while a volume, brightness or message peek shows, so the bar's "pointer left the strip" lines and the screen corners still close it.
5. Add one new source: a keyboard layout change (`HyprlandXkb`) peeks the layout's name. Caps Lock only if the shell already exposes its state; if it does not, say so and skip it.
6. A peek takes no pointer input (N01's empty mask). Drop the old "hide on pointer enter" behaviour; with no input it is not needed.
7. Remove the old module, its import and its `PanelLoader`. Grep every name: `OnScreenDisplay`, `onScreenDisplay`, `OsdValueIndicator`, `OsdMessage`, `VolumeIndicator`, `BrightnessIndicator`, `GammaIndicator`, `quickshell:onScreenDisplay`. The waffle family has files of the same names under `modules/waffle/`; those stay.

## Deletes

- `modules/koompi/onScreenDisplay/` (6 files, 494 lines)
- its import and loader in `KoompiFamily.qml`
- no config key, no keybind, no migration

## Tests to add (fail on `dev` first)

`tests/test_island_peek.sh`, headless as `tests/test_island_shell.sh`:

- `ipc osd show check Saved -1 400`: the island's `state` is `peek`, the row's text is "Saved", no bar; back to `rest` after it;
- `ipc osd show download Getting 40 0`: a bar at 0.4, gone after `osd.timeout`;
- `ipc osd hide`: `rest` at once;
- a volume change on the fixture sink (or the `osdVolume trigger` target if the headless session has no sink): a peek with a bar, and `GlobalStates.osdVolumeOpen` true during it and false after;
- the island open on a page: `osd show` leaves `state` at `open`;
- static: no file under `modules/koompi/onScreenDisplay`, and `KoompiFamily.qml` does not name it.

`tests/test_osd_cli.sh`: point its probe at the new place; the CLI assertions do not change.

## Acceptance (the lead re-runs these)

- `test_island_peek.sh` passes and fails on the wave-1 tree; `test_osd_cli.sh`, `test_island_shell.sh`, `test_keyboard_focus_gated.sh`, `test_motion.sh`, `test_file_length.sh` pass.
- `grep -rn 'onScreenDisplay\|OnScreenDisplay' dots/.config/quickshell/koompi --include='*.qml' | grep -v modules/waffle` finds nothing.
- Switching to the waffle family in a nested session still shows its own volume display (`ipc:panelFamily cycle` or the config seed; say how you checked).
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/N03-hypr 1920x1200`, dark and light:

- `volume`: a volume peek under the bar's centre, icon, percent and bar on one line;
- `muted`: the muted look is different without relying on colour;
- `message`: `ipc:osd show check "Saved to Pictures" -1 3000`; a long Khmer message elides and does not clip;
- `protection`: the warning row;
- `over-fullscreen`: a fullscreen terminal, then a peek; it shows.

## Out of scope

Track-change and timer peeks (N06, N04). Toasts. The waffle family's display.
