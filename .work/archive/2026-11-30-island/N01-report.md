# N01 report: the island shell

## Branch and commits

- Branch: `worktree-agent-a9cf54b9f96edf779`, in the worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a9cf54b9f96edf779`.
- Base: `6f5d3cde9`. Last commit: `9570c787f`.
- `cda69e42d` island: the shell under the bar's centre, its chips, peek and Super+M
- `9570c787f` settings: Island and Open on hover, under Interface
- No push, no merge, no deploy, no `git stash`. Nothing ran against the live session.

## Tests

### test_island_shell.sh before and after

- Before, on a `git archive` export of `6e2a427cd` with the new test copied in:
  `FAIL: keybinds.lua does not bind SUPER + M to quickshell:islandToggle`, exit 1.
  The runtime half cannot run there at all: `modules/koompi/island/` does not exist.
- After, on `9570c787f`, through `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/test_island_shell.sh`:
  static ok, then 21 PASS lines, then `ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists`, exit 0.
  The 21 checks:
  - closed: nothing built, state rest; an unknown page stays shut;
  - open: `open OnDemand true media` and IPC `current` is media; closed again: `rest None`;
  - a peek: `peek None false -`, then gone after its duration;
  - a peek does not replace an open island and leaves it open;
  - a chip hover: `open None true media`; held: `open OnDemand true media`; a held island stays after the pointer leaves, a hover-open one goes;
  - a media chip click opens held, a second click closes;
  - with hoverOpen off, no hover open; with enable off, open does nothing;
  - hoverOpen lands in config.json and reads back on the next start.
  The log at `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N01/island-final.log`.

### Acceptance list (from the full-suite run on `9570c787f`)

- ok: test_island_shell, test_lazy_surfaces (the island builds and stays warm), test_keyboard_focus_gated, test_panel_under_bar, test_motion, test_file_length, test_bar_wiring, test_bar_keys, test_bar_contrast. test_manual_references is also ok.
- `grep -rn mediaControlsOpen` over `modules/koompi/bar` and `modules/koompi/verticalBar` finds nothing (grep exit 1).

### Full suite

`heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on `9570c787f`:

```
229 passed, 2 skipped, 4 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_config_merge.sh test_shell_services.sh test_translation_keys.sh
```

- test_audiod_no_socket and test_shell_services: baseline.
- test_translation_keys: the four new strings ("Ask", "Day", "Island", "Open on hover"). Expected, because translations may not be edited.
- test_overview_tiling (baseline) and the listed environment failures passed this run.
- **test_config_merge is a real regression from N01, and its fix is in a file I do not own.** See below.

### test_config_merge: N01 breaks the defaults dump; the fix is one line in a file N01 does not own

- `dots/.local/share/koompi/libexec/update`, `cmd_dump_defaults` (line 176), stages a hand-picked set of files to load `Config.qml` offscreen: `Config.qml`, `Directories.qml`, `Appearance.qml`, `SystemInfo.qml` and `functions/`.
- `Config.qml` now mounts `IslandOptions {}`, which is not staged, so the dump fails:
  `Config.qml[499:41]: IslandOptions is not a type` -> `dump-config-defaults: quickshell did not produce the defaults` -> `FAIL: the defaults dump failed`.
- This is not only a test failure. `koompi update` (packaged route, lines 542 and 591) dumps the defaults before and after the upgrade to migrate changed defaults into users' `config.json`.
  - On the first update to this tree the post-update dump fails, and on every update after that both dumps fail. The pre-dump only warns; the post-dump fails silently and `apply_defaults_migration ... || true` swallows it.
  - So no user would get any changed default migrated until it is fixed.
- The script's own comment says what to do: "If Config.qml grows a new dependency ... add the missing symlink". The fix:
  ```
  -    for f in modules/common/Config.qml modules/common/Directories.qml \
  +    for f in modules/common/Config.qml modules/common/IslandOptions.qml modules/common/Directories.qml \
  ```
- Proven on a scratch copy, run through heavy.sh with no WAYLAND_DISPLAY or DISPLAY, against this worktree's tree. Files: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N01/updfix/run.sh`, with `update` beside it.
  - shipped script: exit 1 with the error above;
  - fixed script: exit 0, and the dump holds `"island":{"enable":true,"hoverOpen":true,"lyrics":{"enable":true,"online":false},"widgets":["weather","week"]}`, `sidebar.quickSliders.enable` false, and the folded `calendar` `{"locale":"en-GB"}`.
- I did not edit the repo file. The contract says to stop and report a file I need but do not own. **The branch should not merge without that line.** The lead can add it (with the island test, test_config_merge then covers it) or extend N01's ownership.

## Screenshots looked at

The dispatch said the nested Hyprland output is 1280x720. Measured: hyprshot's PNGs here are 1920x1200.

### Attached, `/tmp/N01-hypr` (hyprshot, 1920x1200, dark then light)

- `rest-dark.png`, `rest-light.png`: the media chip (a pause glyph and the Khmer title ចម្រៀងពេលព្រឹក from a fixture MPRIS player) sits left of the workspaces. The light shot is really light (bar `#DFE1E5`, groups `#F0F5ED`).
- Centring, measured on pixel row 8: the workspaces group runs x 919 to 1000, centre 959.5. The screen centre is 960.
- `peek-dark.png`, `peek-light.png` (zoomed crops): the pill hangs from the bar's centre with a concave fillet each side. It shows the volume icon, "Volume" and a bar at 60 %.
- `peek-khmer-dark.png`, `peek-khmer-light.png`: ភាសាខ្មែរ renders whole, with no clipping. There is no bar, because progress -1 means none.
- `open-dark.png` (empty desktop), plus `open-light.png`, `open-over-window-dark.png` and `open-over-window-light.png` (over a kitty window):
  - the island comes out from under the bar with fillets;
  - it shows the Now Playing card: the Khmer title, Fixture Artist, the time, pause, and the wavy progress;
  - no dots, because there is one page;
  - it is 440 px wide, centred.
- Colour at the join. Design 4.5 and job step 4 say `colLayer0`, but the bar is `colBarBackground`, a fixed brand colour, so the join shows a step:
  - dark: bar rgb(11,21,17), island rgb(21,20,20);
  - light: bar rgb(224,226,229), island rgb(234,240,232).

  The right panel (`SidebarRightContent.qml`) uses `colLayer0` too, so the two match each other. I followed the design. If the island should read as the bar growing downward, that is a design call to make: switch the fill to the bar's surface colour.

### Detached, `/tmp/N01-hypr-detached` (hyprshot, `bar.cornerStyle` 1, dark then light)

- The bar floats. Open is a separate card with four rounded corners, one gap below the bar, and the shadow margin.
- The peek is a fully rounded pill under the bar. The Khmer peek renders whole.

### Fit, `/tmp/N01-shell` (shellshot, KWin 1366x768)

- `open-1366.png`: the island spans x 463 to 903 (centre 683 = 1366/2) and ends at y about 198 of 768, so it fits with room to spare. The workspaces are centred at 683.
- `peek-1366.png`: an attached pill, Khmer, centred. This also shows the screen fallback works when `Hyprland.focusedMonitor` is null.
- Tool issue, not mine to fix:
  - `.work/tools/kwinshot.py` fails on this KWin with `kwinshot: unknown QImage format 16` (RGBX8888), so `shot:` steps produce nothing.
  - I took these two shots with a scratch copy that adds `16: ("RGBX", "RGBX")` to `MODES`, run as a `run:` step: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N01/kwinshot16.py`.
  - The lead may want that one entry in the shared tool.

### Logs

`TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign` and `island: page` each count 0 in all three runs:
- `/tmp/N01-hypr/qs.qslog` (decoded with `qs log`);
- `/tmp/N01-hypr-detached/qs.qslog`;
- `/tmp/N01-shell/qs.log`.

The island's only warnings are three `Signal detected: "stateChanged"/"currentChanged"/"builtChanged"` lines. Quickshell's IpcHandler prints these for readable properties; they are harmless. The rest is the nested environment (no portal, PipeWire, polkit, global menu or `hyprland_global_shortcuts_v1` under KWin) and KWin's teardown.

## What it does (for N03 to N08)

- `Island.qml` (Scope):
  - one `IslandWindow` through `LazySurface` (keepWarm 120 s), with namespace `quickshell:island` on `WlrLayer.Overlay`, exclusive zone 0;
  - not built while locked or with `island.enable` off;
  - states `rest`, `peek` and `open` (hover or held). Hover dwell is 250 ms and leave grace 300 ms (`IslandMetrics.qml`);
  - held registers with `GlobalFocusGrab.addDismissable` and takes `OnDemand`; hover and peek take `None`;
  - a peek's input mask is empty;
  - opening calls `Notifications.timeoutAll()`.
- API for later jobs:
  - `Island.show(id, arg, screen, hover)`, `togglePage(id, arg, screen)`, `hold()`, `close()`, `peek({ id, icon, text, progress, duration })`, `available(id)`;
  - `GlobalStates.islandOpen`;
  - signals `GlobalStates.islandPageRequested(page, screen)`, `islandChipHovered(page, screen, hovered)` and `islandPeekRequested(spec)`. Bar widgets and the OSD reach the island through these without importing it.
- Pages:
  - `IslandPages.qml` lists `media`, `day`, `timer`, `ask` with a translated title, an icon and a file;
  - a row whose file is missing is skipped silently; a file that exists but fails to load logs once (`island: page <id> did not load: ...`);
  - the page gets `maxWidth`/`maxHeight`, `opened(arg)`/`closed()`, `initialFocusItem` and `available`.
- Keys inside: `Ctrl+Tab`/`Ctrl+Shift+Tab` change page, `Left`/`Right` do too unless a text input has focus, and `Escape` closes.
- Shortcuts: `islandToggle`, `islandMedia`, `islandCalendar` (day, "calendar"), `islandTodo` (day, "todo"), `islandTimer`, `islandAsk`.
- IPC target `island`:
  - functions: `toggle`, `open`, `close`, `page(id)`, `pageWith(id, arg)`, `peek(icon, text, progress, ms)`;
  - readable: `state`, `current`, `built`.
- Config: `Config.options.island` is `IslandOptions.qml`, with `enable`, `hoverOpen`, `widgets`, and `lyrics { enable, online: false }`.
  - Persistence proven: the probe sets `hoverOpen` false; `config.json` then reads `False`, and a second start reads `true false`.
  - Design section 11's open point is answered: a JsonObject subtype in its own file persists.

## Deviations from the job file

1. **Page path.** Pages are `pages/<Id>Page.qml` (parts may go in `pages/<id>/`), not `pages/<id>/<Id>Page.qml`.
   - Measured with the `quickshell.qmlscanner` log category (experiment in `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/N01/scanx/run.sh`): quickshell 0.3.2 scans the files of an imported directory and follows their imports, but does not recurse into subdirectories.
   - A page one level down, loaded by path with `Qt.createComponent`, failed with "module qs.modules.koompi.mediaControls is not installed".
   - `IslandPages.qml` imports `qs.modules.koompi.island.pages` so the page files are scanned.
   - **Design 4.9 (`docs/design/island-2026-11.md` line 212) and the N03 to N08 job files need this path. I do not own them.**
2. **IPC names.** A readable `current` replaces a readable `page`, and `page(id)` plus `pageWith(id, arg)` replace `page(id, arg)`. Quickshell's IpcHandler cannot have a property and a function with the same name. An IPC call also passes every declared argument, so the one-argument form (`page nope` in the test) and the two-argument form each need their own function.
3. **Fillets.** They are one `Shape` path (`IslandShape.qml`, CurveRenderer), not two `RoundCorner`s, so the fill and the 1 px `colLayer0Border` run as one outline with no seam. Detached uses a plain rounded `Rectangle`.
4. **Detached** also applies when `bar.autoHide.enable` is on or `bar.showBackground` is off (nothing to join to), beside floating, hidden, vertical and fullscreen.
5. **Chips are hover-only wrappers.** `IslandChip` adds a HoverHandler and leaves the clicks to the widget inside:
   - Media's left click now sends `islandPageRequested("media")`, which opens the island held, or closes it if media is already held;
   - Pomodoro's click still starts and pauses the pomodoro, as step 11 says ("leave Pomodoro's own popup alone").
6. **Chips stay** with `island.enable` off, as the plain media and pomodoro widgets; only the hover and click into the island stop. The chips are the bar's own media and pomodoro, and hiding them would remove those widgets.
7. **Page toggling.** `togglePage(id, arg)` closes only when the same page is held open with the same `arg`, so `islandCalendar` then `islandTodo` switches inside `day` instead of closing.
8. **`islandToggle` with no media and no other page** falls back to `media`, which shows its "Nothing playing" state. Today `media` is the only page, so the toggle always opens something.
9. **VerticalMedia.qml.** Its hover popup is suppressed while the island is open (`active: GlobalStates.islandOpen ? false : root.containsMouse`), and it gained `import Quickshell` for `QsWindow`. Both are needed for the left-click change.
10. **Config.qml** is 826 lines: the `calendar` block was folded onto one line and one line mounts `island`. The allow-list row is unchanged.
11. **Docs.**
    - `docs/navigation.md`: the heading said "Five roles" over a five-row table, while lines 510 and 528 already said "six". With the Island row, the heading now says "Six roles" and all three places agree. Nothing else counted roles.
    - Manual page 05 lost "counting from the left as the bar draws them", which is no longer true.

## Left undone, and why

- **`dots/.local/share/koompi/libexec/update` line 176 must stage `modules/common/IslandOptions.qml`.** Without it, test_config_merge fails and `koompi update` cannot dump defaults (see "test_config_merge" above). The file is not N01's, so I stopped there.
- **New strings are not in `translations/*.json`:** "Day", "Ask", "Island", "Open on hover". The contract forbids editing them, so `test_translation_keys` fails on exactly these (a known environment failure, listed in the baseline).
- **Stale comment in a file I do not own.** `modules/koompi/bar/Bar.qml` line 278 says "The right-section popups, left to right as the bar renders them ... 3 pomodoro". The pomodoro now sits beside the workspaces. `Super+Ctrl+3` still reaches it (`test_bar_keys` passes); only the comment is stale.
- **Design doc page path** (deviation 1): not owned.
- **Hovering the timer chip opens nothing** until N04 adds `pages/TimerPage.qml`. This is by design: an unavailable page does nothing.
- **Not verified with a real pointer in Hyprland:** whether a click inside a hover-open island (keyboard focus `None`) hands keyboard focus over once `hold()` switches it to `OnDemand`, or only on the next click. The probe covers the state change (`open None true media`, then `open OnDemand true media`), but no nested tool here can click.
- **Lyrics options** are declared in `IslandOptions` with no UI; N06 owns them.
