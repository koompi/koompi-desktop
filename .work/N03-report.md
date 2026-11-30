# N03 report: the peek replaces the on-screen display

Worker for N03. Worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-adf751fd5346d6844`,
branch `worktree-agent-adf751fd5346d6844`, cut from `dev` at `30692f63c`. Nothing pushed, nothing deployed, no
`./setup`, no live `qs`/`hyprctl`. All logs quoted below are in `/home/userx/.tmp/N03-handoff/logs/`.

## Read this first: `koompi-osd` was already broken, and commit 1 fixes it

Running the new test against a real `qs` showed that `koompi-osd` never reached the shell, before N03 as well as after.
qs 0.3.2 reads a function named `show` after the target as its own `qs ipc show` subcommand, which takes no values.
So `qs ... ipc call osd show -- check Saved -1 400` exits 109 on the client, before it reaches any shell:

```
ipc: The following arguments were not expected: check Saved -1 400
Run with --help for more information.
```

koompi-osd turns exit 109 into `exit 2, "no answer from the shell ... (shell older than this tool?)"`.
test_osd_cli.sh's `arity` shim mode reproduces exactly this message and labels it "a shell without the handler",
which is how it went unnoticed: every row of that test runs against a shim, never a real qs.

Proof, from a window-less qs instance (offscreen, private HOME and runtime dir; script
`.../scratchpad/N03/ipcprobe.sh`) holding `function show(icon: string, message: string, progress: int, duration: int): string`:

```
== ipc call a show -- i hello -1 400                     -> ipc: The following arguments were not expected: i hello -1 400   rc=109
== ipc call a show i hello 40 400                        -> show: The following arguments were not expected: i hello 40 400 rc=109
== ipc call -- a show i hello -1 400                     -> ok hello      rc=0
== ipc call -- a show i -dashed 40 400                   -> ok -dashed    rc=0
== ipc call c put -- i hello -1 400  (not named show)    -> ok hello      rc=0
== koompi-osd's exact shape: ipc --any-display call osd show -- ...  -> rc=109
== the same with -- before the target                    -> ok hello      rc=0
```

The server registers the function correctly (`qs ipc show` lists `function show(icon: string, message: string, progress: int, duration: int): string`).
The client is what fails, so nothing on the shell side can fix it. The job says "same names" and "koompi-osd must work unchanged".
Both cannot hold. I kept the name `show` and changed the caller: commit `93739b462` moves `--` in front of the target
(`call -- osd show "$icon" ...`), which still keeps a message that starts with a dash out of the option parser.
That is one line in `koompi-osd` plus a comment, and the expected argv in test_osd_cli.sh. koompi-osd is in my file
list, but the job named only its header comment, so I made this a separate commit you can drop if you disagree.
`koompi osd` (cli/src/main.zig) runs koompi-osd, so it is fixed by the same line. Nothing else in the repo calls `osd show`.

## Branch and commits (`30692f63c..HEAD`)

| commit | subject |
|---|---|
| `93739b462` | osd: koompi-osd puts -- before the target |
| `bdc34dafe` | island: peeks outlive island.enable |
| `1b6337c10` | island: the peek row centres its line and shows the value |
| `420873ce6` | osd: the island's peek is the on-screen display (was `2779a8d16` before the bus fix was amended in, see "Full suite") |

Each ends with the `Claude-Session:` line, no co-author lines, no `--no-verify`.

## Files changed

`git diff --stat 30692f63c HEAD`: 14 files changed, 462 insertions(+), 530 deletions(-).

- `dots/.config/quickshell/koompi/modules/koompi/island/Island.qml`: the one correction (peeks need only "not locked").
- `.../island/peek/PeekHost.qml`: rewritten. Sources, `osd` and `osdVolume` IPC targets, `osdVolumeTrigger` and
  `osdVolumeHide` shortcuts, `osdVolumeOpen` sync, `tone` key in `show()`.
- `.../island/peek/PeekRow.qml`: value number, warning tone, row centred in the pill.
- `.../island/peek/PeekSpecs.qml`: new singleton, one function per row kind.
- `.../modules/koompi/onScreenDisplay/**`: deleted (6 files, 494 lines).
- `.../panelFamilies/KoompiFamily.qml`: import and `PanelLoader` removed.
- `dots/.local/bin/koompi-osd`: header comment; `--` before the target (see above).
- `tests/test_osd_cli.sh`: retargeted to `island/peek`; argv rows expect `call -- osd show`.
- `tests/test_island_peek.sh`: new.
- Not touched: `OsdSection.qml` (its label "On-screen display" still names the feature; no new string needed),
  `GlobalStates.qml`, `Config.qml`, anything under `modules/waffle/`.

## What the code does

- `PeekHost` (built with the island's Scope, so its targets answer with no window) listens to `Audio.sink.audio`
  volume/muted (only once `Audio.ready`), `Audio.sinkProtectionTriggered`, `Brightness.brightnessChanged` (the focused
  screen's monitor), `Hyprsunset.gammaChangeAttempt` and `HyprlandXkb.currentLayoutName`, and calls `root.island.peek(spec)`.
- Rows: volume `volume_mute`/`volume_down`/`volume_up` + "Volume" + number + bar; muted `volume_off` + "Muted", no bar;
  brightness `light_mode` (or `routine` while the night light is on) + number + bar; gamma `wb_twilight` + number + bar;
  protection `dangerous` + the reason on an `m3error` pill with `m3onError` ink; message: the caller's icon, text and
  optional bar; layout `keyboard` + the layout's name.
- `osd show(icon, message, progress, duration): string` returns "ok"; `osd hide(): string` calls `cancel()` and returns
  "ok"; `osdVolume trigger/hide/toggle` and the two shortcuts keep their names.
- `GlobalStates.osdVolumeOpen` is set from `osdShowing` (a peek of kind volume, brightness, gamma, protection or message
  is up), and clearing it from outside (bar strips, screen corners) cancels such a peek. The old display set the flag
  for all five kinds too, so gamma and protection are included. A layout peek is not the display and does not set it.
- `island.enable` off: `Island.peek` needs only `peekAllowed` (not locked). The window is built for a peek
  (`_peekWhileOff`), and the LazySurface drops it like any warm window. Opening, chips and keys still need `allowed`.

## Acceptance

All heavy runs went through `.work/tools/heavy.sh`; the direct runs are listed under "Deviations", item 9.

1. `test_island_peek.sh` passes. Command:
   `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 bash tests/test_island_peek.sh` (final tree `420873ce6`;
   full output in `logs/test_island_peek.log`, 26 PASS lines, none FAIL):
   ```
   ok   static: the old display is gone, its targets and keys are in the peek
   PASS koompi-osd -i check -m Saved -d 400: exit 0, silent
   ...
   PASS open on a page: an osd line leaves it open
   PASS island.enable off: koompi-osd still peeks, in a window
   PASS   and island open still does nothing
   PASS   then rest
   ok   peek: osd and osdVolume draw in it, osdVolumeOpen follows it, the warning holds, layouts peek, open and off as designed
   exit=0
   ```
   The probe runs the real `Island` as the `koompi` config in headless KWin on a private bus, and runs
   `koompi-osd -i check -m Saved -d 400` itself against it (exit 0, silent). The `island.enable` case:
   `PASS island.enable off: koompi-osd still peeks, in a window` (state `peek`, built `true`),
   `PASS   and island open still does nothing` (state stays `peek`), `PASS   then rest`.
2. Fails on the wave-1 tree: see "Fail-first".
3. `test_osd_cli.sh` (shims and qmllint only, run directly): `osd cli: all checks passed`, exit 0.
   Commit 1's version also passes on the wave-1 tree (`qmllint: OnScreenDisplay, OsdMessage, Battery`).
4. `test_island_shell.sh` (heavy.sh): `ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists`, exit 0.
5. `test_keyboard_focus_gated.sh`: `ok   focus: every layer surface asks for the keyboard only while its flag is open (10 on-demand windows named)`, exit 0.
6. `test_motion.sh`: `ok   probe: every role inside the budget, ...`, exit 0. It is committed as 100644, so
   `./tests/test_motion.sh` gives "Permission denied"; run.sh calls tests through `bash`, and so did I.
7. `test_file_length.sh`: `ok: 1065 files under cap, 29 allow-listed and not grown`, exit 0. Largest touched QML:
   Island.qml 287, PeekHost.qml 157 lines.
8. The acceptance grep, `grep -rn 'onScreenDisplay\|OnScreenDisplay' dots/.config/quickshell/koompi --include='*.qml' | grep -v modules/waffle`,
   is not empty, and cannot be while the waffle family keeps its display:
   ```
   dots/.config/quickshell/koompi/panelFamilies/WaffleFamily.qml:12:import qs.modules.waffle.onScreenDisplay
   ```
   That is the waffle family's import of its own module, spelt with dots, so `grep -v modules/waffle` misses it.
   With `grep -v 'modules[./]waffle[./]'` the output is empty (rc=1). test_island_peek.sh uses that filter.
   The other names step 7 lists (`OsdValueIndicator`, `OsdMessage`, `VolumeIndicator`, `BrightnessIndicator`,
   `GammaIndicator`) have no match outside `modules/waffle/`. `quickshell:onScreenDisplay` is left only in
   `dots/.config/hypr/hyprland/rules.lua:203`, which is not my file; see "For the lead".
9. The waffle family shows its own volume display: see "Waffle".
10. Full suite: see below.

## Fail-first

A throwaway detached worktree at `30692f63c` held only the final `tests/test_island_peek.sh` (no stash). It was
removed afterwards with `git worktree remove --force <that exact path>`.

- The whole test: `FAIL: modules/koompi/onScreenDisplay is still there`, exit 1 (before any compositor starts).
- Its probe half alone (the static block cut out with sed, run in the same tree under heavy.sh): 16 checks fail and
  the test exits 1. The 10 that pass are ones where "rest" is also the right answer there. Quoted failures:
  ```
  FAIL koompi-osd -i check -m Saved -d 400: exit 0, silent: got 'ipc: The following arguments were not expected: check Saved -1 400
  FAIL osd show answers ok: got 'Target not found.', wanted 'ok'
  FAIL osdVolume trigger: a volume peek with a bar, osdVolumeOpen: got 'rest|-|false false', wanted 'peek|volume|true true'
  FAIL the volume warning: an error row, no bar, the display's own: got 'rest|-|-|-|-|false|', wanted 'peek|protection|-1|error|false|true|Exceeded max allowed'
  FAIL island.enable off: koompi-osd still peeks, in a window: got 'rest false', wanted 'peek true'
  FAIL: the peek did not behave as the design says
  ```
  The first line is the wave-1 koompi-osd hitting the qs parser problem.

## Full suite vs baseline

`heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on the four commits, before the bus fix (`2779a8d16`):

```
231 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_off_host_services.sh test_shell_services.sh
```

- `test_audiod_no_socket.sh`, `test_shell_services.sh`: the baseline pair (`FAIL: audiod does not build`, a zig
  `std.Build` error).
- `test_shell_off_host_services.sh` was mine. Once the probe started as `qs -c koompi` (so koompi-osd could reach
  it), the guard counts the test as starting the whole shell and wants the nested session off the host system bus:
  `test_island_peek.sh: the nested session inherits the host system bus`. I added
  `DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus"` to the kwin line and amended it into that commit (`2779a8d16` became `420873ce6`). On `420873ce6`, under heavy.sh
  (`logs/test_shell_off_host_services.log`):
  ```
  ok   static: every test and tool that starts the whole shell has its own system bus address and a stand-in easyeffects
  ok   easyeffects: the shell's login never ran the binary on PATH
  ok   bus: a nested test shell made no connection to the system bus it inherited
  exit=0
  ```
  and test_island_peek.sh passes again (item 1). I did not rerun the whole suite after the amend, which changed one
  env line in one test. Expected on `420873ce6`: 232 passed, 2 skipped, 2 failed (the audiod pair).
- `test_overview_tiling.sh` (a baseline flake) passed this time; `test_window_gaps`, `test_bar_menu_glass`,
  `test_launch_identity` passed. Beyond the baseline: nothing.

## Screenshots

Taken with `.work/tools/hyprshot.sh` (nested Hyprland in headless KWin, under heavy.sh) on the final tree, 1920x1200.
Driver: `.../scratchpad/N03/shots.sh`. The config is `shotrepo`, links to the worktree plus a `shell.qml` holding a
`probe` IPC target. That target sets the sink volume or muted flag, fires `Audio.sinkProtectionTriggered`, and reapplies the theme.
Message rows go through the worktree's own `dots/.local/bin/koompi-osd` (`dark-message koompi-osd rc=0`,
`light-message koompi-osd rc=0` in `logs/shots-run.log`). All are in `/home/userx/.tmp/N03-handoff/shots/`.
`dark-sheet-island-2x.png` and `light-sheet-island-2x.png` stack the centre 560x100 of every row at 2x, which is the quickest way to review them.
I looked at every file in both themes.

| file (`dark-` and `light-`) | what it shows |
|---|---|
| `rest` | bar only, no island (resting, nothing built) |
| `volume` | `volume_up` + "Volume" + "60" + bar at 60% |
| `muted` | `volume_off` + "Muted", no bar, centred in a pill held at its 180 px minimum (`peekMinWidth`) |
| `message` | `check` + "Saved to Pictures" (koompi-osd, no progress), centred |
| `message-bar` | `download` + "Getting" + "40" + bar at 40% (koompi-osd `-p 40`) |
| `khmer` | a long Khmer line through koompi-osd, elided with "…" at the 360 px max (`peekMaxWidth`). Coeng subscripts and vowel signs are whole, nothing clipped top or bottom |
| `protection` | `dangerous` + "Exceeded max allowed" on an `m3error` pill with `m3onError` ink; island state `peek` |
| `fullscreen` | kitty fullscreen (`{"class":"kitty","fullscreen":2}`), the bar covered by the window, the volume peek as a free card at the top edge |

Measured: box of pixels that differ from `*-rest.png` (threshold 24) in the band x 600..1320, y 0..120 (the clock
ticked between shots, so the band keeps it out). In dark the pill is the bar's own colour, so the box is the content.
In light the pill is lighter than the wallpaper, so the box is the pill plus the part of its fillets that passes the threshold (about 10 px each side): 200 for the 180 px minimum, 380 for the 360 px maximum.

```
dark-volume:      x 854..1068 y 50..64  w 214 h 14  centre 961.0
dark-muted:       x 924..996  y 50..66  w 72  h 16  centre 960.0
dark-message:     x 889..1033 y 51..62  w 144 h 11  centre 961.0
dark-message-bar: x 854..1068 y 50..65  w 214 h 15  centre 961.0
dark-khmer:       x 799..1119 y 49..71  w 320 h 22  centre 959.0
dark-protection:  x 857..1064 y 45..71  w 207 h 26  centre 960.5
light-volume:     x 826..1094 y 40..76  w 268 h 36  centre 960.0
light-muted:      x 860..1060 y 40..76  w 200 h 36  centre 960.0
light-message:    x 860..1060 y 40..76  w 200 h 36  centre 960.0
light-message-bar:x 826..1094 y 40..76  w 268 h 36  centre 960.0
light-khmer:      x 770..1150 y 40..76  w 380 h 36  centre 960.0
light-protection: x 842..1079 y 40..76  w 237 h 36  centre 960.5
```

Every row is centred on the screen's 960 within 1 px. Layers, from `hyprctl layers` in the nested session:
- Attached: `quickshell:island` x 824 y 40 w 272 h 36, under `quickshell:bar` h 63.
- Over the fullscreen kitty: the bar layer is still listed but covered. `quickshell:island` sits at x 826 y 0 w 268 h 51, a card at the top edge.

The nested shell's log (`qs log logs/shots-qs.qslog`) has no warning or error from `island/` or `peek/`. What it
does have is the run's usual missing state files, the pipewire context, the portal, and IpcHandler duplicates during the family switch (see "Waffle").

## Waffle

Checked in the same nested session, after the light rows:
- `qs -c koompi ipc call panelFamily cycle` switches the family to waffle. The KoompiFamily loader, with the island and PeekHost in it, unloads.
- `qs ipc show` then lists the waffle family's own `osd` target (`function trigger(): void`).
- `probe osdVolumeOpen` sets `GlobalStates.osdVolumeOpen = true`.
- `waffle-volume.png` / `waffle-volume-crop.png` show the waffle display, the muted speaker glyph with a slider and "0",
  above the waffle taskbar. Layer `quickshell:wOnScreenDisplay` x 851 y 1080 w 218 h 72, bar `quickshell:bar` y 1152 h 48.
  `probe state` answers `true`.

I used the flag, not `qs ipc call osd trigger`. In run 2 that call reached WaffleOSD and threw
`TypeError: Property 'trigger' of object WaffleOSD_QMLTYPE_551(...) is not a function` (WaffleOSD.qml:149 calls
`root.trigger()`; WaffleOSD defines only `triggerBrightnessOsd` and `triggerVolumeOSD`). That is a waffle bug, present before N03.

The log line `IpcHandler at @modules/waffle/onScreenDisplay/WaffleOSD.qml[145:5]: Handler was registered but will
not be used because another handler is registered for target osd` comes from the switch, where both families exist for a moment.
That overlap is old: on `30692f63c` the deleted `OnScreenDisplay.qml:225` also registered `osd`, under the same
KoompiFamily loader. After the switch the waffle handler is the one listed.

## Caps Lock

Not exposed. The only Caps Lock state is the lock screen's own `LockContext.capsLockOn`, refreshed on key events
while the lock surface has focus (`modules/koompi/lock/LockSurface.qml:134-153`). No service exposes it session-wide,
so no Caps Lock peek was added.

## Translation strings

No new `Translation.tr` strings. The rows use existing keys: "Volume", "Muted", "Brightness", "Gamma",
"Exceeded max allowed" (the reason Audio passes). A layout's name and a koompi-osd message are shown as given.
The two GlobalShortcut descriptions are not translated strings (same as before).

## Config keys and migrations

None. No key added, removed or renamed; `osd.timeout` and `island.enable` keep their meaning, with the change that
peeks now show while `island.enable` is off (the design row the lead updated).

## Deviations, and why

1. **koompi-osd's call line changed** (commit 1): see the top section. It is required for koompi-osd to work at all.
2. **Tone reaches the row through `QsWindow.window.island.peekSpec.tone`.** IslandWindow binds only icon, text and
   progress on `PeekRow`, and IslandWindow is not mine. The one-line alternative, if you want it explicit, is
   `tone: win.island.peekSpec?.tone ?? ""` on the `PeekRow` in `IslandWindow.qml` (line ~196), after which the
   `QsWindow` lookup in PeekRow becomes a plain `property string tone: ""`.
3. **`PeekSpecs` singleton.** It is a new file under `peek/`, so a probe can draw any row without a sink, backlight or warning.
4. **`osdVolume toggle`** used to flip `osdVolumeOpen` with no timeout. Now it shows a timed volume peek, or cancels
   one of the display's kinds if it is up.
5. **Gamma bar** runs 0 to 1 over gamma/100. The old display started its bar at `gammaLowerLimit/100`.
6. **Muted shows no bar**: the glyph, the word and the missing bar all differ from the volume row, without relying on colour.
7. **The protection warning outranks the volume level**: a volume change while the warning shows does not replace it.
8. **Row centred in the pill.** N01's row filled the pill and left-aligned its text, so a short line sat at the left
   of a pill held at `peekMinWidth`. It is centred now and still elides at `peekMaxWidth`.
9. **Two runs outside heavy.sh.** (a) The IPC probe above: one offscreen, window-less `qs` for a few seconds, no
   compositor, private HOME and runtime dir. (b) My mistake: `bash tests/test_shell_off_host_services.sh` after the
   bus fix. Its dynamic half starts a nested KWin and shell, so it should have queued. It did not overlap my own
   screenshot run, but it may have overlapped another worker's heavy run. I then reran it under heavy.sh on the final
   tree; that is the result quoted under "Full suite". The light `colors.json` was also made with a direct `matugen`
   run, which writes files only and starts no GUI.
10. **Light screenshots.** `theme toggleLightDark` does nothing in hyprshot's nested session: `switchwall.sh` exits
    at `activate_venv` (no venv in the temp HOME), so no `colors.json` is generated. I generated a light `colors.json`
    from the repo's own matugen template with a scratch config holding only that template (no hooks;
    `matugen color hex '#cbc4cb' -m light`). I copied it into the nested HOME with a `run:` step and called
    `MaterialThemeLoader.reapplyTheme()` from a scratch probe shell (`shotrepo`, links to the worktree, with its own
    `shell.qml`). The dark shots use the shell's built-in default scheme, because hyprshot's HOME has no `colors.json`.

## For the lead (outside my file list; patches ready)

- `docs/navigation.md` still says the island "is not built ... with `island.enable` off" and that "the peek's sources
  land with N03 to N08". `/home/userx/.tmp/N03-handoff/navigation.patch` says what the peek shows, that peeks still
  show with `island.enable` off, and names the `osd`/`osdVolume` targets and shortcuts. It applies cleanly
  (`git apply --check`). By the contract this belongs in the same commit as the behaviour; I could not, because the file is not mine.
- `dots/.config/hypr/hyprland/rules.lua:203` keeps `quickshell:onScreenDisplay` (`no_anim`), which is inert now.
  Step 7 and the design's removal row name it. `/home/userx/.tmp/N03-handoff/rules.patch` deletes the line. No test
  pairs rules.lua namespaces with QML windows.
- `modules/waffle/onScreenDisplay/WaffleOSD.qml:149`: the waffle family's own `osd trigger` throws
  `TypeError: Property 'trigger' of object WaffleOSD_QMLTYPE_551(...) is not a function` (seen in the nested session's
  qs log). This is pre-existing and not mine; the waffle display still opens through `osdVolumeOpen`.
- The acceptance grep in the job needs `grep -v 'modules[./]waffle[./]'` (item 8).

## Open questions

1. Keep commit 1 (`call -- osd show`)? The other way out would be renaming the IPC function, which breaks "same
   names" and every script that calls `osd show` by hand. Both need a koompi-osd change.
2. Should a layout switch set `osdVolumeOpen`? I kept it off: it is not one of the old display's kinds, and the
   bar's volume strip clearing the flag should not cut a layout name short.
