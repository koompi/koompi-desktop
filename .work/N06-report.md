# N06 report: Now Playing page; the media controls popup removed

## Branch, commits, files

- Worktree: `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a56f806281be0381c`
- Branch: `worktree-agent-a56f806281be0381c`, cut from `dev` at `e2e673ae3`. Not pushed, not merged.
- Commits, oldest first:
  1. `bcf289f4f` tests: the island check asks both media chips to open the page. This is the lead-approved edit to `tests/test_island_shell.sh` lines 22-23, in a commit of its own.
  2. `8c00e4aa2` services: shelld's mpris clock, and one player for the chips and the island.
  3. `67f2e4fc4` island: Now Playing page; the media controls popup removed.
  4. `7bde845cd` sidebarRight: the nowPlaying alias lives in the controlCenter IPC handler. This fixes the one new failure the first full-suite run found; see "Full suite".
- `git diff --shortstat e2e673ae3..HEAD`: 32 files changed, 1340 insertions, 924 deletions.

| File | Change |
| --- | --- |
| `services/ShellServices.qml` | `mpris` property, its `state` branch, cleared on daemon restart; new `unsubscribe(service)` |
| `services/MediaClock.qml` | new: holds the mpris subscription, gives `positionMs(bus)` / `advancing(bus)` |
| `services/NowPlaying.qml` | new: the one player, the players without duplicates, the last player, Open, the track peek |
| `island/pages/MediaPage.qml` | rewritten: the page root |
| `island/pages/media/` | new: `MediaTrack`, `MediaArt`, `SeekBar`, `MediaTransport`, `PlayerSwitcher`, `MediaEmpty` |
| `bar/Media.qml`, `verticalBar/VerticalMedia.qml` | `activePlayer` is `NowPlaying.player` |
| `mediaControls/MediaControls.qml`, `PlayerControl.qml` | deleted |
| `controlCenter/CcNowPlayingPage.qml` | deleted |
| `controlCenter/CcMainPage.qml` | Now Playing row and its Mpris import removed |
| `sidebarRight/SidebarRightContent.qml` | `nowPlaying` title, case and page component removed |
| `sidebarRight/SidebarRight.qml` | `nowPlaying` dropped from `showModule`'s list; the `controlCenter` IPC `module("nowPlaying")` opens the island page |
| `panelFamilies/KoompiFamily.qml` | media controls import and loader removed |
| `GlobalStates.qml` | `mediaControlsOpen` removed |
| `modules/common/Appearance.qml` | `mediaControlsWidth`, `mediaControlsHeight` removed (397 to 395 lines) |
| `services/Cava.qml` | the two comments that named the popup; `wanted` unchanged |
| `hypr/hyprland/rules.lua` | the `quickshell:mediaControls` rule removed |
| `docs/navigation.md`, `docs/manual/05-the-strip-along-the-top.md` | see "Docs" below |
| `tests/test_island_media.sh` | new |
| `tests/test_media_empty_state.sh` | deleted, folded into the new test |
| `tests/test_cava_gating.sh`, `test_lazy_surfaces.sh`, `test_launch_paths.sh`, `test_control_center.sh` | references to what was deleted removed or retargeted |
| `tests/test_island_shell.sh` | lines 22-23 only (approved) |

## What changed and where

### The page (`island/pages/MediaPage.qml`, `island/pages/media/`)

- `MediaPage.qml` is a `FocusScope` and always `available: true`. It shows `MediaTrack` while `NowPlaying.live`, otherwise `MediaEmpty`.
  - `initialFocusItem` is the play button. In the empty state it is the Open button, or the page itself when there is no button.
  - `opened()` and `closed()` hold and release `MediaClock`, so shelld's mpris runs only while the page shows.
  - When `live` flips while the page is shown, focus moves to the new `initialFocusItem`.
  - Keys: `Space` play or pause, `N` next, `P` previous. These need no modifiers and work only while live.
  - Width is `26 em` of the normal size, capped by `maxWidth`: about 416 px at the default size, which is the design's 440 less the island's padding.
- `MediaTrack.qml`, in order:
  - the switcher, shown only with two or more players;
  - art and the title column: title in the title face at `larger`, artist and album in `colSubtext`;
  - elapsed, the seek bar and remaining (`−m:ss`). Both times take the width of the longest (a `TextMetrics`), so the bar's ends do not move;
  - the transport.
  - A repaint `Timer` (250 ms, reason in a comment) runs only while the page is shown and visible and the player is advancing.
- `MediaArt.qml`: a 64 px `ClippingRectangle` with `rounding.small` and a music-note plate until the image is Ready.
  - A `file://` URL is read in place.
  - `http(s)` and `data:` covers are fetched once into `Directories.coverArt/<md5>`: `curl -4 -sSLf`, or a base64 decode, through a `.part` file. This is the old card's path, kept.
- `SeekBar.qml`:
  - a 4 px line in `colBarElementBackgroundActive`, with the fill and the handle in `colPrimary`. The handle is 10 px, or 14 px on hover, focus or drag;
  - focusable only when seekable;
  - `Left`/`Right` step 5 s and are accepted, so the island does not switch pages;
  - click or drag seeks on release; the accessible role is Slider, named "Seek".
- `MediaTransport.qml`: previous and next as `IslandIconButton`; play or pause as the one filled `colPrimary` circle, with a focus ring.
- `PlayerSwitcher.qml`: one tab per player from `NowPlaying.players`. The current tab is filled and DemiBold; a click calls `MprisController.setActivePlayer`.
- `MediaEmpty.qml`: the plate, "Nothing playing", and an "Open %1" `IslandPill` that is visible when a last entry is known.
- The page draws on the island's own surface: no card, no `colLayerN` fill, no shadow. `test_island_media.sh` checks this statically.

### Services

- `ShellServices.qml`:
  - `property var mpris`, filled from `state` messages only while mpris is wanted;
  - cleared when the daemon restarts;
  - `unsubscribe(service)`, which sends `{cmd: "unsubscribe"}` and drops the service's state and outage.
- `MediaClock.qml` (singleton):
  - `hold(who, on)` keeps a map of holders. The first holder subscribes to `mpris` and the last release unsubscribes.
  - `positionMs(bus)`:
    - With an anchor: `position_us + (now − at_ms)·1000·rate` while advancing, clamped to `length_us`.
    - Without an anchor, or when shelld reports mpris unavailable: the Quickshell player's own `position`.
  - `advancing(bus)` follows the anchor's flag, else `isPlaying`. Nothing in it ticks.
- `NowPlaying.qml` (singleton): the bar chips read it, so it lives while a bar does, and there is one per shell.
  - `players`: MprisController's list with the duplicate filter. The rule is the old one, moved, plus one fix (see deviations).
  - `player`: the active player, or the copy of it the filter kept.
  - `live`: the player exists, is not Stopped, has a title and is not the stale active player.
  - `lastPlayer` and `lastEntry` are remembered on every active-player change.
  - `openLastPlayer()` raises the player's window if Hyprland has one with that app's class, else calls `LauncherSearch.launch(entry)`. It then closes the island.
  - The track peek fires on a title or artist change, after a 200 ms settle, because players send the two as separate changes.
    - It raises `GlobalStates.islandPeekRequested({ id: "track", icon: "music_note", text: "title · artist", progress: -1, duration: 0 })`.
    - It is skipped for the first track a player shows, the same track again, the island open, the volume peek open, and the player's window focused (`HyprlandData.activeWindow.class` against the desktop entry or identity).

### Chips

`bar/Media.qml` and `verticalBar/VerticalMedia.qml`:
- `activePlayer` is now `NowPlaying.player`, so a chip and the page never name two players, and referencing it keeps the singleton alive.
- Left click still calls `islandPageRequested("media", …)`.
- Middle click and the side buttons are unchanged.

### Removal

- Removed:
  - the `mediaControls/` directory, with its IPC target `mediaControls` and the shortcuts `mediaControlsToggle`, `mediaControlsOpen` and `mediaControlsClose`;
  - the loader and import in `KoompiFamily.qml`;
  - `GlobalStates.mediaControlsOpen`;
  - the `quickshell:mediaControls` layer rule;
  - the two `Appearance` sizes;
  - `CcNowPlayingPage.qml` and its row;
  - the right panel's `nowPlaying` page, title and module name.
- `controlCenter module nowPlaying` now calls `GlobalStates.islandPageRequested("media", null)`.
- The waffle family's own `mediaControls` target is untouched.

### Docs

- `docs/navigation.md`:
  - The island section gains four lines: what Now Playing shows and its keys, the empty state and Open, `MediaClock` and `module nowPlaying`, and the peek rule.
  - The launch paragraph says "Now Playing's Open button".
  - The class-less window line says "Now Playing".
  - The `controlCenter module` list: `nowPlaying` opens the island page.
  - The quick settings paragraph has no Now Playing row and adds "What is playing is not here; it is the island's Now Playing page."
  - "Display, Battery and Edit open as pages".
  - The lazy-surface list and the Motion paragraph no longer name the media controls.
  - The Panel contract table loses the "Media controls" row.
- `docs/manual/05-the-strip-along-the-top.md`: five lines after the `Super+M` line: what the page shows, the keys, tabs and the empty state, middle click, and the peek.

## Acceptance

All runs had `HYPRLAND_INSTANCE_SIGNATURE` unset. Heavy tests ran through `.work/tools/heavy.sh`, one call per test, on `67f2e4fc4`. Logs are in `/home/userx/.tmp/N06-handoff/logs/accept/`.

### The acceptance grep

```
$ grep -rn 'mediaControls\|MediaControls\|CcNowPlayingPage' dots/.config tests docs --include='*' | grep -v 'modules[./]waffle[./]\|docs/design/' | wc -l
0
```

The new test spells its patterns `media[C]ontrols`, so it never contains the literal string.

### Appearance.qml

```
$ git show e2e673ae3:dots/.config/quickshell/koompi/modules/common/Appearance.qml | wc -l
397
$ wc -l dots/.config/quickshell/koompi/modules/common/Appearance.qml
395 dots/.config/quickshell/koompi/modules/common/Appearance.qml
```

### Heavy tests

Each ran as `env -u HYPRLAND_INSTANCE_SIGNATURE .work/tools/heavy.sh bash tests/test_<name>.sh`. Every one exited 0.

```
test_island_media rc=0
test_island_shell rc=0
test_bar_wiring rc=0
test_bar_contrast rc=0
test_motion rc=0
test_lazy_surfaces rc=0
test_launch_paths rc=0
test_control_center rc=0
test_island_day rc=0
test_island_peek rc=0
```

Output tails, one per test:

- `test_island_media.sh`: 38 PASS, 0 FAIL.
  ```
  PASS the player gone: Nothing playing, and Open Alpha
  PASS what it was is still known
  PASS the open button has the focus
  PASS Open Alpha closes the island
  ok   island media: Now Playing on toggle, the anchor's position and the player's without it, Space N P and a seek on the bus, one peek per new track at rest, the switcher, module nowPlaying, Open Alpha through koompi-launch, nothing fetched
  ```
- `test_island_shell.sh`:
  ```
  ok   static: Super+M toggles the island, no slide rule, the bar's media opens the island
  ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists
  ```
- `test_bar_wiring.sh`:
  ```
  ok   source: no rightSidebarButton, clock, glyph and bell toggle their panels in both bars, the dot is on the bell, uptime in About only
  ok   headless: modes, update glyph, Control Center glyph, bell, clock in order; clicks wired; dot on the bell, no count; battery percent
  ```
- `test_bar_contrast.sh`:
  ```
  ok   contrast: every bar text colour reaches 4.5:1 in dark and light, solid and glass
  ```
- `test_motion.sh`:
  ```
  ok   probe: every role inside the budget, Reduce Motion collapses spatial roles, the ladder and the waffle with them, the thinking dots hold still, the real drawer and search pill settle inside it, quickshell started the probe once
  ```
- `test_lazy_surfaces.sh`:
  ```
  ok   lazy surfaces: not built while closed, built on open, kept warm or dropped, a drawer on a closed sidebar
  ```
- `test_launch_paths.sh`:
  ```
  ok   launch paths: waffle start menu, folder, taskbar and search start apps through koompi-launch, a pin under the other class reads as pinned, a window with no class is nobody's
  ```
- `test_control_center.sh`:
  ```
  ok   probe: module wifi opens the panel on the Wi-Fi list; one list open at a time
  ok   probe: Edit lists the optional modules, Space shows one, and it joins the list above Edit
  ```
- `test_island_day.sh`:
  ```
  ok   island day: tasks in order, tick and add, focus by argument, weather off, tiles by key, event days, Space starts the timer, one peek and the notification, nothing fetched
  ```
- `test_island_peek.sh`:
  ```
  ok   peek: osd and osdVolume draw in it, osdVolumeOpen follows it, the warning holds, layouts peek, open and off as designed
  ```

### Static tests

These ran directly, because none of them starts a compositor or a shell.

```
=== test_file_length
ok: 1081 files under cap, 29 allow-listed and not grown
=== test_keyboard_focus_gated
ok   focus: every layer surface asks for the keyboard only while its flag is open (10 on-demand windows named)
=== test_cava_gating
ok: Cava.wanted is MprisController.isPlaying alone
=== test_translation_keys   (expected: my two new strings)
FAIL: 2 Translation.tr literal(s) have no key in en_US.json:
"Previous"
"Seek"
```

### Re-run on `7bde845cd` (after the showModule fix)

These are the tests that touch `controlCenter module` or `showModule`, each through `heavy.sh`. Logs are in `/home/userx/.tmp/N06-handoff/logs/rerun/`.

```
test_island_media rc=0            (38 PASS, 0 FAIL; "PASS controlCenter module nowPlaying opens the island's page, not the panel")
test_control_center rc=0          ok   probe: Edit lists the optional modules, Space shows one, and it joins the list above Edit
test_sidebar_drawer_binds rc=0    ok: Super+Alt+C/D/T open the island, the sidebar names no moved page, its 3 drawer pages are dispatched, Super+Alt+N is unbound
```

### Notes on the runs

- `test_island_media.sh` also passed once before the commits. After that run I changed only header comments in the page parts. The run above is on the committed tree.
- An earlier run on the same code failed one check, "a new track at rest peeks its title and artist, once for two chips". The peek request was raised once, with the right text. The probe read `island.peekSpec` in the same `stateChanged` handler, before the binding had updated. I fixed the probe (`Qt.callLater`, see open questions). Nothing in the shell changed.

## Fail-first

I made a throwaway detached worktree at `e2e673ae3`, the wave-2 tree my branch was cut from:
`git worktree add --detach /home/userx/.tmp/N06-handoff/failfirst e2e673ae3`.
- I copied in only my new and updated tests: `test_island_media.sh`, `test_cava_gating.sh`, `test_control_center.sh`, `test_launch_paths.sh`, `test_lazy_surfaces.sh` and `test_island_shell.sh`.
- I also copied in the shapes submodule's files (not committed anywhere), because a fresh worktree has the submodule empty and the shell cannot load without it.
- The heavy tests ran through `heavy.sh`.
- I then removed it with `git worktree remove --force /home/userx/.tmp/N06-handoff/failfirst`. `git worktree list` no longer shows it.
- Script: `/home/userx/.tmp/N06-handoff/failfirst.sh`. Logs: `/home/userx/.tmp/N06-handoff/logs/failfirst/`.

```
test_cava_gating rc=0
test_island_media rc=1
test_control_center rc=1
test_launch_paths rc=1
test_lazy_surfaces rc=0
test_island_shell rc=0
```

The FAIL lines:

```
test_island_media:   FAIL: the media popup's directory is still there
test_control_center: FAIL: the right panel still has a Now Playing row or page; the player is the island's
test_launch_paths:        FAIL now playing: ran to the end  got="ReferenceError: NowPlaying is not defined" want="no error"
                     FAIL: the waffle launch, pin or class-less window checks above failed
                     FAIL: Open <player> on Now Playing did not raise the player's window, so the next check proves nothing
```

- `test_island_media.sh` stops at its first static failure, so its dynamic half did not run on the old tree. On that tree the probe would also fail to load, because `NowPlaying` and `MediaClock` do not exist.
- Three tests pass on the old tree, as expected, because they assert no new behaviour:
  - `test_cava_gating`: its pattern moved from `mediaControlsOpen` to any `GlobalStates.` flag, and the old `wanted` already read `isPlaying` alone.
  - `test_lazy_surfaces`: it only lost the media popup's row.
  - `test_island_shell`: its replaced check asserts that the chips open the island page, which N01 already did.

## Full suite

Both runs went through `heavy.sh`, with `HYPRLAND_INSTANCE_SIGNATURE` unset. The baseline in `.work/BACKLOG.md` is 229 passed, 2 skipped, 3 failed (`test_audiod_no_socket`, `test_shell_services`, and the `test_overview_tiling` flake).

**Run 1, on 67f2e4fc4** (`logs/suite.log`)
```
231 passed, 2 skipped, 4 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh test_sidebar_drawer_binds.sh test_translation_keys.sh
```
- `test_sidebar_drawer_binds` was a new failure that I caused: "SidebarRight.showModule no longer lists the pages it accepts". I had added `nowPlaying` to `showModule` as a redirect, and the test reads that function's accept list.
- Fix, in 7bde845cd: `showModule` is back to its original list without `nowPlaying`. The `nowPlaying` alias now lives in the `controlCenter` IPC handler's `module()`. The bar status icons are the only emitters of `sidebarRightModuleRequested`, so nothing else needs the alias.

**Run 2, on 7bde845cd** (`logs/rerun/suite.log`, `suite rc=1`)
```
232 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh test_translation_keys.sh
```
- `test_audiod_no_socket` and `test_shell_services`: the baseline's "audiod does not build", unchanged.
- `test_translation_keys`: only my two new strings, as expected. The JSON is not mine to edit.
  ```
  FAIL: 2 Translation.tr literal(s) have no key in en_US.json:
  "Previous"
  "Seek"
  ```
- `test_overview_tiling` passed in both runs.
- `test_sidebar_drawer_binds` passes. Before the suite, the same script re-ran `test_island_media` (rc=0, 38 PASS), `test_control_center` (rc=0) and `test_sidebar_drawer_binds` (rc=0).
- Against the baseline, the failures are the same set, with `translation_keys` in place of the flake. The suite counted 237 tests, against the baseline's 234. My branch adds one test file (`test_island_media.sh`) and deletes one (`test_media_empty_state.sh`). Both e2e673ae3 and HEAD have 238 `tests/test_*` files, so the 3 extra tests are not from this branch. My guess is that they landed on dev after the baseline was recorded, but I did not check that.

## Screenshots

All shots are in `/home/userx/.tmp/N06-handoff/shots/`, and I looked at each one. The raw runs, with their logs, are in `raw-dark/`, `raw-light/` and `raw-1366/`.

**How they were taken**
- `/home/userx/.tmp/N06-handoff/shoot.sh dark|light` runs `hyprshot.sh` at 1920x1200.
- The fixture is the test's own MPRIS player (`fixture/player.py`, copied out of `test_island_media.sh`), on the nested session's private bus:
  - "Chromium" (entry `chromium`, which is installed on this host, so "Open Chromium" resolves). Its tracks are "Rain over Tonle Sap", then a long Khmer track, with a `file://` cover.
  - "mpv", with a `data:` cover.
- hyprshot's `koompi-shelld` stub exits at once, so these shots exercise the fallback: the position is read from the player.
- **Light run.**
  - `seed/colors-light.json` comes from `matugen color hex '#cbc4cb' -m light` with a scratch config holding only the repo's `colors.json` template, under the throwaway HOME `seed/home`. `#cbc4cb` is the shell's default primary. The file has 49 keys.
  - A `run:` step copies it into the nested HOME. Then `printf '\n' | tee -a lighttree/.../shell.qml` makes the shell reload.
  - `lighttree/` is a byte-identical scratch copy of this worktree's `dots/.config/{hypr,quickshell/koompi,fontconfig}`, taken before the last commit. The last commit changes only an IPC alias, so it does not affect the visuals.
- **1366 run.** `shoot1366.sh` runs `shellshot.sh` at 1366x768: KWin and the shell with no Hyprland, one player.

**What each shot shows**
- `media-dark.png`, `media-light.png`: the page under the bar's centre, about 436x180 px including the island's padding.
  - The cover is 64 px with small rounding.
  - "Rain over Tonle Sap" is in the title face. "Sreymom Keo" and "Monsoon Sessions" are in the subtext colour.
  - `1:28` and `−2:38` sit at the two ends of the seek bar, with the handle at 1:28.
  - Previous, then a filled pause circle (light grey on dark; purple with a white glyph on light), then next.
  - The island's page dots are below. There is no card inside the island and no second shadow.
  - The bar chip names the same track.
- `media-long-dark.png`, `media-long-light.png`: the Khmer title and the long Khmer artist line both end in an ellipsis inside the column. The album, the times (`2:36`, `−4:15`) and the transport stay where they were; nothing clips and nothing is pushed. The chip's title is cut off with an ellipsis as well.
- `media-two-players-dark.png`, `media-two-players-light.png`:
  - A tab row, "Chromium" and "mpv", with mpv current (filled, DemiBold).
  - The page shows "Lullaby for Dara" by Vanna Sok, with the `data:` cover decoded and drawn.
  - The rest of the layout is unchanged under the row.
- `media-empty-dark.png`, `media-empty-light.png`: both players have quit.
  - The plate with a note, "Nothing playing" in the title face, and an "Open Chromium" pill (primary). The page is shorter than the live one.
  - The bar has no media chip.
- `track-peek-dark.png`, `track-peek-light.png`: the peek is taken 0.6 s after `Next` at rest.
  - It is a single row under the bar: a note icon and the new Khmer title, cut off with an ellipsis in the peek's width. The title is so long that the "· artist" part is past the ellipsis.
  - `track-peek-late-*` shows the same peek 0.3 s later.
  - My first take, at 0.35 s, caught the island still growing, because NowPlaying waits 200 ms before raising the peek. That is why the delay is longer now.
- `right-panel-dark.png`, `right-panel-light.png`: taken while mpv plays; the chip shows "Lullaby for Dara".
  - The panel shows the date, the quick settings tiles, Brightness, Volume and "No notifications".
  - There is no Now Playing row. That row used to show whenever a player existed.
  - In light the desktop behind stays dark, because the nested session has no wallpaper (as in N04); the bar, the island and the panel are light.
- `media-1366-shellshot.png`: the same page at 1366x768. It sits under the centre of the bar and fits with room to spare.
- **Island opening.** No first open looked dropped in any run: every `island page media` call showed the page.

## Deviations, with reasons

1. **`ShellServices.unsubscribe()` added.** The brief gave me "the `mpris` property and its `state` branch". MediaClock subscribes only while the page shows, so the page needs a way to stop. shelld's protocol already has `unsubscribe`, and the daemon tears the service down, so the function also drops the service's last state and any outage.
2. **The remembered player lives in a new `services/NowPlaying.qml`, not in `MediaClock.qml`.** The lead's correction allowed either. It also holds the duplicate filter, the shared `player` and the track peek, so it is a separate singleton from the clock.
3. **The chips show `NowPlaying.player` instead of `MprisController.activePlayer`.** Otherwise, with a duplicate pair, the chip could name the copy the filter dropped while the page named the one it kept. Reading `NowPlaying` is also what keeps the singleton alive with the bar, as the lead asked. This changes `activePlayer` in the two chip files; nothing is restyled.
4. **The duplicate filter has one fix.** The rule is unchanged: a title contains the other's, or position and length are within 2 s; the copy with art wins. The inner loop now skips players already grouped (`!used.has(j)`). In the old code a player could join two groups and be listed twice.
5. **The spectrum is gone from the page.** The brief said to keep the quiet spectrum behind the transport "if it still reads; drop it if it fights the text". On a page about 160 px tall, with the times and the seek bar right above the transport, it sat behind the controls and their labels. The bar's media strip still draws it, and `Cava.wanted` is unchanged.
6. **"At rest" for the peek means `!GlobalStates.islandOpen && !GlobalStates.osdVolumeOpen`.** I own neither `Island.qml` nor `peek/**`, so I read the global flags. `Island.peek()` also drops a peek while the island is open.
7. **"The player's window is focused" uses `HyprlandData.activeWindow.class`.** It matches against the player's desktop entry or identity, case-insensitively, or through `DesktopEntries.heuristicLookup` ids. An empty class or entry never matches, because `heuristicLookup("")` returns an arbitrary app.
8. **`controlCenter module nowPlaying` toggles.** `islandPageRequested` goes through `Island.togglePage`, so calling it while the page is already open closes it. Every other route to the page behaves the same way.
9. **Open closes the island** after it raises or launches the player, like the popup it replaces.
10. **The test's `koompi-shelld` is a stand-in, not the real binary.** It is a small Python script that answers `hello`, logs commands, and emits `mpris` state built from the fixture players' own anchors, written as JSON. It answers `unavailable`/`no_bus` when a flag file exists, and emits `hyprland` state with a focused class when the test names one. The brief allowed "a shim that replays an mpris state line; say which": this is that shim. N02's real binary is not built in this worktree.
11. **The fixtures use the system `python3 -I` with `gi`, not `uv`.** The fixture MPRIS player needs PyGObject from the system (`gi.repository.Gio`), which a uv environment would not see without building it. The test skips its dynamic half when `gi` is missing. The PNG cover is made with the stdlib.
12. **`test_media_empty_state.sh` is deleted, not retargeted.** Its J03 assertions ("Nothing playing", "Open Alpha", the remembered entry launched exactly once through `koompi-launch`, nothing fetched) are in `test_island_media.sh`, so the two tests do not assert the same thing.
13. **Header comments.** Services keep their neighbours' multi-line header style. The page parts follow `day/`: one lowercase line giving a reason.

## New Translation.tr strings

- New: `"Previous"` (the previous button's tip) and `"Seek"` (the seek bar's accessible name).
- Reused, with keys already in `en_US.json`: `"Next"`, `"Play"`, `"Pause"`, `"Nothing playing"`, `"Open %1"`, `"Unknown Title"`, `"%1 · %2"`.
- `test_translation_keys.sh` fails on this branch for these two only. I did not edit the translation JSON.

## Open questions and things left for the lead

- **Left for you, as you asked.** `koompi-session:12` and `WaveVisualizer.qml:15` still mention the old media popup in comments. I did not touch them.
- **Not mine, and still naming the old things.** I left all three alone:
  - `docs/brainstorm/sections/09-cheatsheet.html` still has a "Media popup" entry. It is brainstorm material, and the acceptance grep does not match it.
  - `shell-services/shelld/tests/mpris_player.py:2` has a docstring that names `tests/test_media_empty_state.sh`. That test is now deleted, and `shell-services/` is not mine. `test_shelld.py:23` says "the desktop's own media controls" in a general sense, which is still true.
  - `modules/waffle/**` keeps its own `mediaControls` IPC target, as the brief says.
- **The duplicate rule's position clause is inherited, and it is loose.** Two unrelated players that are both at 0:00 with lengths within 2 s, or both without a track, collapse into one entry. I kept the rule as the brief asked. Tightening it is a `MprisController`/filter decision.
- **Two refused commands, reported and not routed around.**
  - Earlier in the job, a Bash command that ran `rm -r` on variable paths was refused. I re-ran the same check in the scratchpad without `rm`.
  - Twice, a compound command that mixed `cd` with `git` (or with an inline Python edit) was refused by the worktree guard. I re-ran the same steps as plain separate commands from the worktree, using the editor tool for the file edits.
- **The peek check in the test reads the island one event-loop turn later** (`Qt.callLater` in the probe). `Island.state` turns to `"peek"` before the `peekSpec` binding has caught up. Reading both in the same `stateChanged` handler saw a null spec. This is a property of `Island.qml`'s bindings, not a bug in the page, but anyone writing a probe against `island.peekSpec` will meet it.
- **No live-host check.** Nothing was deployed. A repository pass is not proof that the live desktop works.
