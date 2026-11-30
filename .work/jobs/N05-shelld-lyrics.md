# N05: `lyrics` served by koompi-shelld

Design: `docs/design/island-2026-11.md` sections 5 and 8. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 2. Rust. Runs beside N03 and N04 (QML, no shared file).
Depends on: N02 merged, and the lead has added `"lyrics"` to `members` and `koompi-lyrics = { path = "lyrics" }` under `[workspace.dependencies]` in `shell-services/Cargo.toml`. If either is missing, stop and report.

## Goal

A service that knows the lyrics of the track that is playing and which line is current, from files on this computer first, and from the network only when the user has said so.

## Files owned

- new `shell-services/lyrics/**` (`Cargo.toml`, `src/`, `tests/`)
- `shell-services/shelld/**` (`Cargo.toml`, `src/`, `tests/test_shelld.py`, `PROTOCOL.md`)

Not yours: `shell-services/Cargo.toml`, `Cargo.lock`, `shell-services/mpris/**`, any QML. `services/Lyrics.qml` is N08's.

## Lead's corrections (2026-11-30, read these first; they override the text below)

- **Done by the lead** in the base commit: `lyrics` is a workspace member, `koompi-lyrics = { path = "lyrics" }` is declared, `shell-services/lyrics/` holds an empty stub crate (yours to fill), `Cargo.lock` has its package entry, and `tests/test_shell_services.sh` names `lyrics` as the third crate allowed to spawn a subprocess (the consented `curl`).
- **`koompi-lyrics` must not depend on `koompi-mpris`.** `tests/test_shell_services.sh` allows only `koompi-service` as a cross-crate dependency; shelld is the one member that consumes the others. So the crate defines its own small input types (track: bus name, title, artists, album, length, url; anchor: position_us, at_ms, rate, advancing) and shelld's glue (yours: `shelld/**`) maps N02's `mpris_wire` view into them. Read N02's notes in `/home/userx/workspace/koompi/koompi-desktop/.work/N02-report.md` ("For N05"): follow shelld's `Mpris` view, not the crate's `MprisState`.
- **Cargo.lock:** you may commit the lock lines cargo writes for `koompi-lyrics`'s own dependency list and `koompi-shelld`'s `koompi-lyrics` edge, in their own commit. Any other lock change (a version, a new package, a checksum): stop and report.
- `tests/test_shell_services.sh` fails at baseline only on the audiod build (zig 0.17); show yours fails there and nowhere earlier.

## Deps the lead adds first

- Workspace member `lyrics` and the `koompi-lyrics` path entry. Reason: a worker may not edit the workspace manifest.
- No external crate. The crate uses `tokio`, `serde`, `serde_json`, `thiserror` and `koompi-service`, all declared (not `koompi-mpris`; see the corrections above). The online lookup runs `curl` as a child (`tokio::process`); a TLS client crate would re-lock the workspace for one GET, and `curl` is already a package the desktop needs (`Weather.qml` uses it).

## Do

1. **Parse LRC.** `[mm:ss.xx]` and `[mm:ss.xxx]` tags, several tags on one line, an `[offset:±ms]` header, other `[key:value]` headers ignored, blank lines kept as rests, CRLF, a UTF-8 BOM. A file with no time tags is plain lyrics: `synced: false`, lines in order, every `t_ms` null. Output sorted by time. Khmer and other non-Latin text passes through untouched.
2. **Find lyrics for a track, in this order.**
   - A sidecar: when the track's `url` is a `file://` path, the same path with `.lrc`. Percent-decode the URL properly.
   - The cache: `$XDG_CACHE_HOME/koompi/lyrics/<key>.lrc`, where the key is a hash of normalised artist, title and length rounded to the second. A cached "not found" is remembered for a week so a missing song is not asked for again on every play.
   - Online, only if allowed (below).
3. **Online lookup, by consent only.** The service holds a flag `online`, false at start. It fetches only when `online` is true, or for the current track when a `lookup` command arrives. With the flag false and nothing local, the status is `needs_consent` and no process is started. The request sends the title, the first artist, the album if known and the length, and nothing else: no account, no machine id. Use a generic user agent. Time out at 10 s. A failure is `offline`; an empty answer is `not_found`. Confirm the service's request and response shape against lrclib.net's own API documentation before writing the call, and quote the part you relied on in the report. The fetch command is `curl` unless `KOOMPI_LYRICS_FETCH` names another program with the same arguments, which is how the tests shim it.
4. **Follow the player.** shelld feeds the crate the active player from the `mpris` service's state inside the daemon (one `MprisService`, shared with N02's service, not a second bus connection; the crate itself does not import `koompi-mpris`). On a track change, resolve lyrics. For synced lyrics compute the current line from the position anchor and sleep until the next line's time; re-anchor on every mpris state change (pause, seek, rate). No polling.
5. **State**, a whole snapshot per change:
   `{ track: { bus_name, title, artist, length_us } | null, status, synced, lines: [{ t_ms, text }], index, source }`
   with `status` one of `none` (nothing playing), `local`, `cached`, `online`, `searching`, `needs_consent`, `not_found`, `offline`; `source` one of `sidecar`, `cache`, `lrclib`, null; `index` the current line, -1 before the first. A line change emits one snapshot.
6. **Commands.** `configure { online: bool }`; `lookup` (fetch for the current track once, whatever the flag); `forget` (delete the current track's cache entry). A command with no track is `bad_request`.
7. **Inert until subscribed**, like every service. Unsubscribe stops the timer and drops the watch. If `mpris` is unavailable, `lyrics` is `unavailable` with the same reason.
8. `PROTOCOL.md`: the `lyrics` row, the state, the commands, and one paragraph stating the consent rule as a guarantee a consumer can rely on.

## Deletes

Nothing.

## Tests to add (fail first)

- `shell-services/lyrics/tests/`: parser cases (each form in step 1, a malformed tag skipped, Khmer text round-trips); key normalisation; sidecar path from a percent-encoded `file://` URL; current-line index for a position before, on and after a line and after an offset header.
- The consent test, in `test_shelld.py` with `KOOMPI_LYRICS_FETCH` pointing at a stub that appends to a file and prints a canned answer: a track with no local lyrics and `online` false gives `needs_consent` and the stub's file is empty; `lookup` runs the stub exactly once and gives `online` with lines; replaying the same track gives `cached` and the stub is not run again; `configure { online: true }` and a new unknown track runs it once.
- A fixture player and a three-line `.lrc` sidecar: `local`, then `index` moves 0, 1, 2 as the fixture's position passes each time; pausing stops the changes; a `Seeked` back to 0 gives `index` 0.
- `XDG_CACHE_HOME` is a temp dir in every test; nothing touches the real cache.

## Acceptance (the lead re-runs these)

- In `shell-services`: `heavy.sh cargo test -p koompi-lyrics -p koompi-shelld` and `heavy.sh cargo build --release --locked -p koompi-shelld` succeed.
- `heavy.sh python3 -I shell-services/shelld/tests/test_shelld.py` passes; the new cases fail on the wave-1 tree.
- `grep -rn 'lrclib' shell-services` finds the host in one place only.
- With the network unplugged from the test (no route in the fixture's environment), every test still passes: nothing in the suite reaches the internet.
- `tests/test_file_length.sh` and `tests/test_shell_services.sh` pass. `git diff --stat` shows no change to `shell-services/Cargo.toml`.
- Full suite: no failure that is not in the baseline.

## Screenshots

None. In the report, paste the `state` line for `needs_consent`, the one after `lookup`, and two consecutive line changes.

## Out of scope

Any QML or settings. Word-level (enhanced LRC) timing. Translating lyrics. Embedded tags inside audio files. Other lyric providers.
