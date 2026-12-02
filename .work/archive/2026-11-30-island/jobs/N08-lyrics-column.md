# N08: the lyrics column and its consent

Design: `docs/design/island-2026-11.md` sections 4.7 (Lyrics), 5 and 8. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` and the `lyrics` section of `shell-services/shelld/PROTOCOL.md` first.
Wave 4. Depends on: N05 and N06 merged. Runs alone.

## Goal

When the playing track has lyrics on this computer, the Now Playing page widens and shows them, the current line lit. When it has none, the page says so and offers to look them up online, naming what is sent. Nothing is fetched before that.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- new `modules/koompi/island/pages/media/Lyrics*.qml`
- `modules/koompi/island/pages/MediaPage.qml` (add the column and its toggle)
- new `services/Lyrics.qml`
- `services/ShellServices.qml`: the `lyrics` property and its `state` branch
- `modules/settings/PrivacyConfig.qml`: one row

Elsewhere:

- `docs/design/island-2026-11.md`: the status line at the top, and section 11 where something is now verified
- `docs/navigation.md`: only if a sentence about the island says lyrics are not built
- new `tests/test_island_lyrics.sh`

Not yours: anything in `shell-services/` (if the protocol lacks something, stop and report), `IslandOptions.qml` (`island.lyrics.enable` and `island.lyrics.online` exist), `services/MediaClock.qml`.

## Lead's corrections (2026-12-01, after N05, N06 and N07 landed; read these first, they override the text below)

Cut your branch from `dev` at `c099ea319`. Read the contract's section "The island as N01 built it", then `.work/N06-report.md` and `.work/N05-report.md` (its "Deviations" section).

**Now Playing as N06 built it**

- `pages/MediaPage.qml` is a `FocusScope`, always `available`. It shows `MediaTrack` while `NowPlaying.live`, else `MediaEmpty`.
  - `opened()` and `closed()` set `shown` and call `MediaClock.hold("page", on)`; `Component.onDestruction` releases it too.
  - Keys on the page: `Space`, `N`, `P`. `Left` and `Right` belong to the seek bar while it has the focus.
  - Width is `26 em` capped by `maxWidth`, about 416 px. Your column widens it from there.
- `pages/media/`: `MediaTrack` (switcher row, art and title column, times and seek bar, transport), `MediaArt`, `SeekBar`, `MediaTransport`, `PlayerSwitcher`, `MediaEmpty`.
- `services/NowPlaying.qml` (singleton): `player` is the player the page shows, `live`, `players`. `matches()` compares the lyrics state's `track.bus_name` with `NowPlaying.player.dbusName`.
- `services/MediaClock.qml` is the pattern for `Lyrics.qml`: a map of holders, subscribe on the first, unsubscribe on the last.
- `ShellServices.unsubscribe(service)` exists now (N06). Use it. Extend the line that clears `mpris` there to clear `lyrics` too, and clear `lyrics` beside `mpris` when the daemon restarts.

**Ownership changes**

- Added: `pages/media/MediaTrack.qml`, for the lyrics toggle on the player row and nothing else.
- Added: `docs/navigation.md`, one sentence about lyrics in the island section, beside the Now Playing lines. Also `docs/manual/05-the-strip-along-the-top.md`, one sentence after the Now Playing lines.
- Not yours: `NowPlaying.qml`, `MediaClock.qml`, the other parts in `pages/media/`, and `tests/test_island_media.sh`, which must pass unchanged. If you need any of them, ask.

**Things the brief does not know**

- shelld's `lyrics` follows shelld's own `mpris` `active`. That can differ from `NowPlaying.player`, and nothing on the wire pins a player (PROTOCOL.md: "`pinned` is reserved"). So with two players, picking the other one in the switcher shows no column. That is the "does not match" rule. Do not try to pin, do not add a protocol command, and name the case in the report.
- A line click seeks the way `SeekBar` does: `player.position = t_ms / 1000` on `NowPlaying.player`, only when it matches and `canSeek`.
- The toggle's key must not collide with `Space`, `N` or `P`. `L` is free; say it in the docs.
- The album: N05 sends `album_name` when the player names one. So the consent line and the Privacy row say "title, artist, album and length", as Do 3 and 5 already do.
- Send `configure` on subscribe, on every change of `island.lyrics.online`, and on the first `lyrics` state after an `unavailable` (PROTOCOL.md, `lyrics` commands). Do 1 says this; the test must prove the reconnect case too.

**The real run (acceptance)**

- Build the daemon in your worktree: `heavy.sh cargo build --release --locked -p koompi-shelld` (in `shell-services/`; N05's took 59 s).
- `hyprshot.sh` now takes `HYPRSHOT_SHELLD=<worktree>/shell-services/target/release/koompi-shelld` and runs that binary instead of its stub. The nested session has a private bus, a temp HOME and its own `XDG_CACHE_HOME`, so the daemon sees the fixture player and never the live one.
- Put the `.lrc` beside the fixture's `file://` url, so the status is `local`. Keep `island.lyrics.online` false. Any fetch in that run is a failure; say in the report how you know none happened.
- The fixture MPRIS player: copy the one in `test_island_media.sh` (system `python3 -I` with `gi`) into your test and your shots. N06's shot scripts are at `/home/userx/.tmp/N06-handoff/shoot.sh` and `shoot1366.sh`.

**Carried over from N06's corrections**

- The peek is `island/peek/**`. It is not yours and this job raises no peek.
- The island's first open after a start no longer falls back to rest (`ffab41293`). If a first open looks dropped, say so.
- The acceptance grep drops `grep -v 'modules[./]waffle[./]\|docs/design/'`.
- Light shots: `theme toggleLightDark` does nothing in the nested session. Seed a light `colors.json` as N04 and N06 did (N06: `/home/userx/.tmp/N06-handoff/seed/`), and work on a scratch copy of the config, never on your worktree.
- New strings go through `Translation.tr`. Do not edit the translation JSON; `test_translation_keys.sh` failing on your branch for that reason only is expected. The lead adds the keys at merge. Say so in the report.
- Any test file outside your list: ask first, one commit per approved edit.
- Baseline suite failures: `test_audiod_no_socket` and `test_shell_services` ("audiod does not build"); `test_overview_tiling` is a flake. So in Acceptance, `test_shell_services.sh` may fail for the audiod reason only; show that its other checks pass.
- A fresh worktree has the `modules/common/widgets/shapes` submodule empty and the shell will not load. Copy its files from the main checkout (without its `.git`), as N06 did, and never commit them.

## Evidence

- N05's `lyrics` state: `{ track, status, synced, lines: [{ t_ms, text }], index, source }`; commands `configure { online }`, `lookup`, `forget`. The daemon never fetches unless `online` is true or `lookup` is sent.
- `ShellServices.qml` keeps one property per service and a `state` branch each; `subscribe(service)` is idempotent, and a service is inert until subscribed.
- `Config.options.island.lyrics.enable` (true), `island.lyrics.online` (false).

## Do

1. **`services/Lyrics.qml`.** Subscribes to `lyrics` only while the Now Playing page is shown and `island.lyrics.enable` is true; unsubscribes when the page closes, so the daemon's line timer stops. On subscribe, on the first `lyrics` state after an `unavailable` one (the daemon resets `online` to false then, so consent fails closed; see PROTOCOL.md), and on every change of `island.lyrics.online` it sends `configure { online }`. Exposes `status`, `synced`, `lines`, `index`, `source`, `matches(player)` (the state's track is the player the page shows), `lookup()`, `forget()`.
2. **The column** (`LyricsColumn.qml` and parts).
   - Shown beside the player when `matches` and `status` is `local`, `cached` or `online`: the page's `implicitWidth` grows to about 660 and the island resizes on `elementResize`. Stacked under the player when `maxWidth` is too small.
   - Synced: three lines visible, the previous and next in `colSubtext`, the current larger in `colOnLayer0`. A line change moves the list with `elementMove`; with Reduce Motion it swaps. A long line wraps to two lines and then elides. Clicking a line seeks there if the player can seek.
   - Plain (`synced` false): the text scrolls by hand, no highlight, a small "Not timed" label.
   - A footer line in `colSubtext` naming the source: "From a file beside the song", "Saved on this computer", "From lrclib.net".
3. **No lyrics, and consent.**
   - `needs_consent`: the column is one compact row, not the full width: "No lyrics on this computer", a button **Look up online**, and under it "Sends the title, artist, album and length to lrclib.net". The button sends `lookup` for this track only. Beside it a checkbox "Always look up", which sets `island.lyrics.online`.
   - `searching`: the same row with a progress indicator and the button disabled.
   - `not_found`: "No lyrics found". `offline`: "Could not reach lrclib.net" and a Try again button. Neither repeats the request by itself.
   - `none`, or the track does not match: no column.
4. **Toggle.** A lyrics button on the player row hides or shows the column for this session (`chat`-style icon, toggled state not by colour alone). It does not change the config.
5. **Settings, Privacy.** One row: "Look up song lyrics online", a switch on `island.lyrics.online`, with the line "Sends the title, artist, album and length of the song to lrclib.net". Follow the page's existing rows.
6. **Design doc.** Update the status line and section 11 for what this campaign has now built and checked.

## Deletes

Nothing.

## Tests to add (fail first)

`tests/test_island_lyrics.sh`, headless, with a `koompi-shelld` shim that replays scripted `lyrics` state lines and records the commands it receives (no real daemon, no network):

- island closed: the shim has received no `subscribe` for `lyrics`;
- page open with a `local` synced state: the column is shown, the page is wider, the current line's text is `lines[index]`; a new state with `index + 1` moves the highlight;
- a state whose track is a different player than the one shown: no column;
- `needs_consent`: the row shows the lrclib line; the shim has received `configure {"online": false}` and no `lookup`; activating Look up online sends exactly one `lookup`;
- ticking "Always look up" writes `island.lyrics.online: true` to the config and sends `configure {"online": true}`;
- `island.lyrics.enable` false: no subscribe, no column;
- page closed: the shim receives `unsubscribe`.

## Acceptance (the lead re-runs these)

- `test_island_lyrics.sh` passes and fails on the wave-3 tree; `test_island_media.sh`, `test_island_shell.sh`, `test_shell_services.sh`, `test_file_length.sh`, `test_motion.sh` pass.
- One real run in a nested session with the real `koompi-shelld`, a fixture player and a `.lrc` beside its file: the highlighted line follows the music (state it in the report with the two shots below).
- `grep -rn 'lrclib' dots/.config/quickshell/koompi` finds only user-facing strings, never a URL that is fetched: the QML makes no request.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/N08-hypr 1920x1200`, dark and light:

- `lyrics`: player and column side by side, the current line clearly the lit one, the source line under it;
- `lyrics-later`: ten seconds on; a different line is lit;
- `lyrics-khmer`: Khmer lines; shaping and wrapping are right, nothing clips;
- `consent`: the "No lyrics on this computer" row with the button and the sentence about what is sent;
- `not-found`, `offline`;
- `privacy`: the Settings row.

`shellshot.sh ... 1366x768`: the column stacks under the player and both fit.

## Out of scope

Lyrics in the bar chip or as a peek. Word-level highlighting. Editing or uploading lyrics. Other providers.
