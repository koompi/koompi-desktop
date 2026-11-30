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
