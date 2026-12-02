# N06: Now Playing page; the media controls popup removed

Design: `docs/design/island-2026-11.md` sections 4.7 (Now Playing), 4.8 (track peek), 5, and the music rows of 6 and 7. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 3. Depends on: N01 and N02 merged, and N04 merged (it edited the two `SidebarRight*.qml` files you also edit). Runs beside N07; the one shared file is `docs/navigation.md`, by section.

## Goal

The island's Now Playing page is the one place to see and control what is playing. The media controls popup, its state, shortcuts, IPC target and layer rule are deleted, and so is the right panel's Now Playing page.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- `modules/koompi/island/pages/MediaPage.qml` (N01's wraps the old card; replace it) and new `pages/media/**` for its parts
- delete `modules/koompi/mediaControls/**`
- `modules/koompi/bar/Media.qml`, `modules/koompi/verticalBar/VerticalMedia.qml`
- `modules/koompi/controlCenter/CcNowPlayingPage.qml` (delete), `controlCenter/CcMainPage.qml` (the Now Playing row only)
- `modules/koompi/sidebarRight/SidebarRightContent.qml`, `SidebarRight.qml`: the `nowPlaying` page, title and module name only
- `panelFamilies/KoompiFamily.qml`: remove the media controls import and loader
- `GlobalStates.qml`: remove `mediaControlsOpen`
- `services/ShellServices.qml`: the `mpris` property and its `state` branch
- new `services/MediaClock.qml`
- `services/Cava.qml`: only the comment that names the popup
- `modules/common/Appearance.qml`: remove `mediaControlsWidth` and `mediaControlsHeight`

Elsewhere:

- `dots/.config/hypr/hyprland/rules.lua`: the `quickshell:mediaControls` rule
- `docs/navigation.md`: the media controls rows (Keyboard map, Panel contract, Motion, the launch paragraph that names the media controls) and the Now Playing mentions in "The quick settings". Not the Workspaces section, not the left sidebar rows (N07).
- `docs/manual/05-the-strip-along-the-top.md`
- `tests/test_media_empty_state.sh`, `test_cava_gating.sh`, `test_lazy_surfaces.sh`, `test_launch_paths.sh`, `test_control_center.sh` (the Now Playing row), new `tests/test_island_media.sh`

Not yours: `services/MprisController.qml` (its player list, priority and `playerctl` poll stay), `modules/waffle/**` (its action center has its own `mediaControls` target and keeps it), `island/Island.qml`, anything in `shell-services/`.

## Lead's corrections (2026-11-30, read these first; they override the text below)

- Read the contract's section "The island as N01 built it". The page root is `pages/MediaPage.qml`, parts in `pages/media/`. It stays `available` always: "Nothing playing" is a state of the page, not its absence.
- You do not own `Island.qml`, `peek/**` or `MprisController.qml`. So:
  - the remembered last player (step 3) lives in a new singleton under `services/` that you own (or in `MediaClock.qml`), not in the island and not in the page;
  - the track-change peek (step 6) is raised with `GlobalStates.islandPeekRequested({ id: "track", icon, text, progress: -1, duration: 0 })` from that singleton, which `bar/Media.qml` references so it exists while the bar does; never once per screen;
  - `controlCenter module nowPlaying` and any other old entry opens the page with `GlobalStates.islandPageRequested("media", null)`.
- The attached island is filled with the bar's colour (`colBarBackground`, commit `45c0e4a66`). The page draws on that surface: no grey card inside it, no second shadow.
- `MediaPage.qml` today reads `Appearance.sizes.mediaControlsWidth` and `mediaControlsHeight`; your page replaces it before the two sizes go.
- `.work/tools/kwinshot.py` now reads QImage format 16.

## Lead's corrections (2026-12-01, after N03 and N04 landed)

- N03 replaced the on-screen display with the peek (`island/peek/PeekHost.qml`, `PeekSpecs.qml`), and peeks now show with `island.enable` off. Your track peek goes through `islandPeekRequested` as above; do not touch `peek/**`.
- N04 took the cards and the Calendar, To Do and Timer drawer pages out of the right panel, and `Super+M` now opens on Day when nothing plays (`test_island_shell.sh` asserts `day`). Your edits to `SidebarRight*.qml` are on top of N04's.
- The island's first open after the shell starts used to fall back to rest (fixed in `ffab41293`). If a first open looks dropped in your shots, say so; it is not expected any more.
- The acceptance grep must drop the waffle family's dotted imports too: `grep -v 'modules[./]waffle[./]\|docs/design/'`.
- Light screenshots: `theme toggleLightDark` does nothing in hyprshot's nested session. Seed a light `colors.json` as N04 did (report deviation 9, `.work/N04-report.md`): `matugen ... -m light --dry-run --json hex` under a throwaway HOME, copy it into the nested HOME with a `run:` step, then `printf '\n' | tee -a <scratch copy>/shell.qml` so the shell reloads. Work on a scratch copy of the config, never on your worktree.
- New strings: write them through `Translation.tr`; do not edit the translation JSON. `test_translation_keys.sh` fails on your branch for that reason only, and the lead adds the keys at merge. Say so in the report.
- Any test file outside your list: ask first, one commit per approved edit.

## Evidence (at `6e2a427cd`)

- `mediaControls/MediaControls.qml` (248 lines): the popup, `lastPlayer` remembered across a player quitting, `openLastPlayer()` through `LauncherSearch.launch`, duplicate-player filtering, IPC `mediaControls`, three shortcuts. `PlayerControl.qml` (325 lines): the card.
- `tests/test_media_empty_state.sh` (J03): "Nothing playing", "Open <player>", the remembered entry launches through `koompi-launch`.
- `controlCenter/CcNowPlayingPage.qml` embeds `PlayerControl`; `CcMainPage.qml:291-297` is its row; `SidebarRight.qml:36` lists `nowPlaying` as a module.
- `rules.lua:211`: `quickshell:mediaControls`, `ignore_alpha = 1`.
- N02's `mpris` state carries, per player, `position { position_us, at_ms, rate, advancing }`.

## Do

1. **The page** (`pages/MediaPage.qml`, parts in `pages/media/`, about 440x170).
   Art 64 px with `rounding.small` (a music-note plate when there is none), title in the title face, artist and album in `colSubtext`, elapsed time, a seek bar, remaining time, then previous, play or pause, next. Draw on the island's surface: no card inside the card, no second shadow. Keep the quiet spectrum behind the transport if it still reads; drop it if it fights the text.
   Keys: `Space` play or pause, `Left` and `Right` seek 5 s when the seek bar has focus, `N` and `P` next and previous. `initialFocusItem` is the play button.
2. **Several players.** A switcher row when `MprisController` lists more than one after the existing duplicate filter; keep that filter's rule, moved with the code.
3. **Nothing playing.** "Nothing playing" and "Open <last player>", with the remembered player and the launch path exactly as J03 built them. The memory has to live in a Scope that exists while the island is closed, not in the page, because the page is destroyed with the window.
4. **Position.** `services/MediaClock.qml` subscribes to `mpris` on `ShellServices` only while the page (or, later, the lyrics) is shown, and gives `positionMs(dbusName)` from the anchor. The seek bar and the times read it, matched to the Quickshell player by bus name. When the service is `unavailable` or has no entry for the player, fall back to the Quickshell player's own `position`. A repaint timer for the seek bar runs only while the page is visible and the player is advancing; its interval is a written number.
5. **Chip.** `bar/Media.qml`: left click opens the island on this page (N01 set that), middle click and the side buttons keep their transport actions. Restyle nothing else. `VerticalMedia.qml` the same.
6. **Peek.** On a track change, when the island is at rest and the player's window is not the focused one: title and artist for the peek's default time. Never for the same track twice in a row.
7. **`islandToggle`** already prefers this page while something plays; check it still does with the real page.
8. **Remove the popup.** The directory, the loader and import, `GlobalStates.mediaControlsOpen`, the `mediaControls` IPC target and the three shortcuts, the layer rule, the two `Appearance` sizes, `CcNowPlayingPage.qml`, its row in `CcMainPage.qml`, the `nowPlaying` page, title and module name in the right panel. `controlCenter module nowPlaying` over IPC now opens the island's page instead, so a script that used it still lands on the player.
9. **Docs.** `docs/navigation.md`: `Super+M` is the island (N01 wrote the row; remove the old one), the Panel contract and Motion lines that name the media controls, the quick settings paragraph (no Now Playing row), the sentence listing who tells the shell about a launch. Manual page 05: where the playing media sits in the bar.

## Deletes

- `modules/koompi/mediaControls/` (2 files, 573 lines)
- `GlobalStates.mediaControlsOpen`; shortcuts `mediaControlsToggle`, `mediaControlsOpen`, `mediaControlsClose` in the koompi family; IPC target `mediaControls` in the koompi family
- `rules.lua` line for `quickshell:mediaControls`
- `Appearance.sizes.mediaControlsWidth`, `mediaControlsHeight`
- `controlCenter/CcNowPlayingPage.qml`, its row and its drawer page
- no config key (`media.filterDuplicatePlayers` is read by `MprisController` and stays); no migration

## Tests to add (fail on `dev` first)

`tests/test_island_media.sh`, headless with a fixture MPRIS player on a private bus and a `koompi-shelld` that is the real binary built in your worktree (or a shim that replays an `mpris` state line; say which):

- `ipc island toggle` with the fixture playing opens on `media`; title and artist match the fixture;
- Space pauses the fixture (its `PlaybackStatus` on the bus is Paused);
- the shown position is within one second of the fixture's after five seconds, and it stops advancing when paused;
- with shelld's `mpris` unavailable, the position still shows (the fallback);
- the player quits: "Nothing playing" and "Open Alpha"; activating it calls the `koompi-launch` shim (the J03 assertions, carried over);
- a track change at rest yields a peek with the new title; the same title again yields none;
- static: no `mediaControls` directory, no `mediaControlsOpen` anywhere under the koompi family, no `quickshell:mediaControls` in `rules.lua`.

Update: `test_media_empty_state.sh` is folded into the new test or retargeted at the page (do not leave two tests asserting the same thing); `test_cava_gating.sh`, `test_lazy_surfaces.sh`, `test_launch_paths.sh` and `test_control_center.sh` lose their references to what was deleted.

## Acceptance (the lead re-runs these)

- `test_island_media.sh` passes and fails on the wave-2 tree; the updated tests pass; `test_island_shell.sh`, `test_bar_wiring.sh`, `test_bar_contrast.sh`, `test_file_length.sh`, `test_motion.sh`, `test_keyboard_focus_gated.sh` pass.
- `grep -rn 'mediaControls\|MediaControls\|CcNowPlayingPage' dots/.config tests docs --include='*' | grep -v 'modules/waffle/\|docs/design/'` finds nothing.
- `Appearance.qml` is two lines shorter.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/N06-hypr 1920x1200`, dark and light, with a fixture player that has art:

- `media`: the page; one clear primary control; times aligned to the seek bar's ends; no nested card;
- `media-long`: a long Khmer title and a long artist; they elide, nothing clips or pushes the controls;
- `media-two-players`: the switcher row;
- `media-empty`: "Nothing playing" and the open button;
- `track-peek`: the peek after a track change;
- `right-panel`: no Now Playing row.

`shellshot.sh ... 1366x768`: `media` fits.

## Out of scope

Lyrics (N08). Moving `MprisController.qml` onto shelld. The lock screen's or the waffle family's player. Volume per player.
