# N01: the island shell

Design: `docs/design/island-2026-11.md` sections 4.1 to 4.6, 4.9, 4.10 and 9. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 1. Depends on: nothing. Runs beside N02 (Rust, no shared file).
Every later job plugs into what this one fixes, so the names in "Contract" below are final.

## Goal

A new surface, the island: at rest it is chips in the bar beside the workspaces, a peek is a small pill under the bar's centre, and open is a panel that comes out from beneath the bar and shows one page at a time.
After this job `Super+M` opens it, it holds one real page (the existing player card), and a later job can add a page by adding files.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- new `modules/koompi/island/`: `Island.qml` (the Scope: `LazySurface`, `IpcHandler`, `GlobalShortcut`s, state), `IslandWindow.qml`, `IslandShape.qml`, `IslandPages.qml` (registry), `IslandPageDots.qml`, `IslandChip.qml`, `IslandMetrics.qml`, `peek/PeekHost.qml`, `peek/PeekRow.qml`, `pages/media/MediaPage.qml`. Split further as the 400-line cap needs.
- new `modules/common/IslandOptions.qml`; `modules/common/Config.qml`: one line in, one line out (below).
- `GlobalStates.qml`: add `islandOpen`.
- `panelFamilies/KoompiFamily.qml`: one `PanelLoader`.
- `modules/koompi/bar/BarContent.qml`: the two chip slots.
- `modules/koompi/bar/Media.qml` and `modules/koompi/verticalBar/VerticalMedia.qml`: the left-click target only.
- `modules/waffle/actionCenter/WaffleActionCenter.qml`: one `GlobalShortcut` alias. This is the campaign's only waffle edit; it is needed because the bind changes name.
- new `modules/settings/interface/IslandSection.qml`, its `qmldir` line, and its row in `modules/settings/InterfaceConfig.qml`.

Elsewhere:

- `dots/.config/hypr/hyprland/keybinds.lua`: line 72 only (`SUPER + M`). The file is at its allow-list row; replace the line, add none.
- `dots/.config/hypr/hyprland/rules.lua`: rules for `quickshell:island`.
- `docs/navigation.md`: the Island role and its rows, and the paragraph that lists the bar's right end in order. The main checkout has uncommitted edits in this file's Workspaces section; do not touch that section.
- `docs/manual/05-the-strip-along-the-top.md`: where the playing media and the running pomodoro sit.
- `tests/test_lazy_surfaces.sh` (add the island), new `tests/test_island_shell.sh`.

## Do

1. **Window** (4.2). One `PanelWindow` through `LazySurface`, namespace `quickshell:island`, `WlrLayer.Overlay`, exclusive zone 0, anchored to the bar's edge (top, or bottom when `bar.bottom`), centred. Let the compositor place it under the bar's exclusive zone as `SidebarRight.qml` does; do not add a `barHeight` margin on top of that. Mask: the island's shape; empty during a peek. Not built while `GlobalStates.screenLocked` or `island.enable` is false.
2. **Screen.** Key and IPC open on the focused monitor; a chip opens on its own screen. `Hyprland.focusedMonitor` may be null (headless KWin): fall back to the first screen so `shellshot.sh` can draw it.
3. **States** (4.3). `rest`, `peek`, `open`, with `open` either hover or held. Hover dwell 250 ms, leave grace 300 ms, both written numbers. A click or key inside a hover-open island makes it held. Held registers with `GlobalFocusGrab.addDismissable` and takes `OnDemand`; hover and peek take `None`. Opening calls `Notifications.timeoutAll()`.
4. **Shape** (4.5). `colLayer0`, 1 px `colLayer0Border`. Attached to a full-width bar: square top, a concave fillet each side with `RoundCorner`, bottom corners `rounding.large`. Detached (floating bar, hidden bar, vertical bar, fullscreen window on that monitor): all four corners rounded, one `hyprlandGapsOut` from the edge, the usual shadow. A peek uses `rounding.normal`.
5. **Motion** (4.6). A `reveal` property 0 to 1, the content moving inside a clipping window, `elementMoveEnter` in and `elementMoveExit` out, as `SidebarRight.qml` does it; the window stays visible until `reveal` is 0. Width and height follow the page with `elementResize`. Page swap is an opacity move on `elementMoveFast`. Add `no_anim` for `quickshell:island` in `rules.lua`; `tests/test_panel_under_bar.sh` must stay green.
6. **Pages** (4.9). `IslandPages.qml` lists `media`, `day`, `timer`, `ask` in that order, each with `id`, a translated title, a Material icon and the file `pages/<id>/<Id>Page.qml`. Build each with `Qt.createComponent`; a row whose component is not `Ready` is skipped without a log line per frame. The island sizes to the page's implicit size, clamped to the screen less two outer gaps, and gives the page `maxWidth` and `maxHeight`. Call `opened(arg)` and `closed()` when they exist; focus `initialFocusItem` when held; honour `available`.
7. **The one page.** `pages/media/MediaPage.qml` wraps the existing `mediaControls/PlayerControl.qml` for the active player, with its "Nothing playing" state, the way `controlCenter/CcNowPlayingPage.qml` embeds it. N06 replaces this file. Do not edit `mediaControls/`.
8. **Page row.** `IslandPageDots.qml`: one button per available page, the current one a short bar in `colPrimary`, each with a tooltip. Hidden when only one page exists.
9. **Keys inside.** `Ctrl+Tab` and `Ctrl+Shift+Tab` change page; `Left` and `Right` do too unless a text input has focus; `Escape` closes.
10. **Peek** (4.3, 4.8). `Island.peek({ id, icon, text, progress, duration })` shows `PeekRow` (icon, one elided line, optional thin bar) for `duration` or `Config.options.osd.timeout`. It is ignored while the island is open. A second peek replaces the first and restarts the timer. N03 ports the on-screen display onto this; do not touch `onScreenDisplay/` here.
11. **Chips** (4.2). In `BarContent.qml`, move the Media and Pomodoro `BarGroup`s out of the right cluster into two slots anchored to the left and right sides of `middleSection`, so the workspaces stay at the true centre (the comment on the Pomodoro group says why it left the centre once). The left section must end at the left chip. Keep each group's existing `visible` condition. Wrap each in `IslandChip { page: "media" }` and `{ page: "timer" }`: hover dwell opens that page when `island.hoverOpen`, and an unknown or unavailable page does nothing. Change `Media.qml`'s and `VerticalMedia.qml`'s left click from `GlobalStates.mediaControlsOpen` to the island's media page. Leave Pomodoro's own popup alone (N04).
12. **Keys and IPC** (4.4). Shortcuts `islandToggle`, `islandMedia`, `islandCalendar`, `islandTodo`, `islandTimer`, `islandAsk`; each page shortcut calls `show(pageId, arg)` and toggles shut if that page is already held open. `islandToggle` opens on `media` when `MprisController.hasActiveMedia`, else on the first available page. IPC target `island` with `toggle`, `open`, `close`, `page(id, arg)`, `peek(icon, text, progress, ms)` and readable `state`, `page`, `built`. `keybinds.lua:72` becomes `hl.dsp.global("quickshell:islandToggle")` with the description `"Shell: Toggle island"`. In `WaffleActionCenter.qml` add a second `GlobalShortcut` named `islandToggle` that does what its `mediaControlsToggle` does.
13. **Config** (4.10). `IslandOptions.qml` is a `JsonObject` with `enable`, `hoverOpen`, `widgets`, and `lyrics { enable, online }` at the defaults in 4.10. Mount it in `Config.qml` with one line, and fold one of that file's existing one-property blocks onto a single line so the file does not grow (`notifications.monitor` already is one line). Prove in the probe that a value set through `Config.options.island` is written to `config.json` and read back. If a subtype in its own file does not persist, stop and report; do not inline the block.
14. **Settings.** `IslandSection.qml`: two switches, "Island" (`enable`) and "Open on hover" (`hoverOpen`). Nothing else.
15. **Docs.** In `docs/navigation.md`: a sixth role (Island, "what is live right now, and what is my day", `Island.qml`, `Super+M`, `islandOpen`), an Entry points row, the keyboard map rows that exist after this job (`Super+M`), a Panel contract row, a Motion sentence. Fix "Five roles" and the two places that count them. Say in one line that pages and the peek's sources land with N03 to N08 and point at the design doc. The paragraph "The bar's right end reads, left to right" loses media and the running pomodoro, and a sentence says they sit beside the workspaces; manual page 05 the same. Do not rewrite the media controls rows; N06 does.

## Deletes

Nothing. The media controls popup stays until N06; after this job it has no key and no bar click, only its IPC target.

## Tests to add (fail on `dev` first)

`tests/test_island_shell.sh`, in the shape of `tests/test_lazy_surfaces.sh` and `tests/test_media_empty_state.sh` (real scope, headless KWin, private bus, own runtime dir, `koompi-shelld` and `koompi-launch` as PATH shims):

- closed: `island.built` is false and `state` is `rest`;
- `ipc island open`: `state` is `open`, `page` is `media`, the window's keyboard focus is `OnDemand`; `close`: back to `rest` and `None`;
- `ipc island page nope`: stays shut, no error in the log;
- `ipc island peek volume_up Test 50 400`: `state` is `peek`, focus `None`, mask empty, and `rest` again after the duration;
- a peek while open does not change `state`;
- with `island.enable` false, `open` does nothing;
- a value written to `Config.options.island.hoverOpen` lands in the config file;
- static: `keybinds.lua` binds `SUPER + M` to `islandToggle` and has no more lines than its allow-list row; `rules.lua` has no `slide` rule for the island.

`tests/test_lazy_surfaces.sh`: the island joins the table of surfaces.

## Acceptance (the lead re-runs these)

- `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/test_island_shell.sh` passes, and fails on `6e2a427cd`.
- `test_lazy_surfaces.sh`, `test_keyboard_focus_gated.sh`, `test_panel_under_bar.sh`, `test_motion.sh`, `test_file_length.sh`, `test_bar_wiring.sh`, `test_bar_keys.sh`, `test_bar_contrast.sh` pass.
- Full suite: no failure that is not in the baseline.
- `grep -rn 'mediaControlsOpen' dots/.config/quickshell/koompi/modules/koompi/bar dots/.config/quickshell/koompi/modules/koompi/verticalBar` finds nothing.

## Screenshots

`hyprshot.sh <worktree> /tmp/N01-hypr 1920x1200`, dark, then again with light mode seeded:

- `rest`: the bar with a fixture MPRIS player; the media chip sits left of the workspaces, the workspaces are centred on the screen (measure it), nothing is drawn below the bar.
- `peek`: after `ipc:island peek volume_up Volume 60 3000`; a pill under the bar's centre, joined to the bar.
- `open`: after `ipc:island open`; the player card inside the island, fillets at the top, no gap to the bar, no overlap with the bar.
- `open-over-window`: the same with a terminal tiled under it.
- `detached`: with `bar.cornerStyle` 1 seeded; a rounded card one gap below the bar.

`shellshot.sh ... 1366x768`: `open` fits the screen.
Check `qs.qslog` and `qs.log` for the four error words in the contract.

## Out of scope

The real Now Playing page, lyrics, the peek's volume and brightness sources, Day, Timer, Ask. Removing anything.
