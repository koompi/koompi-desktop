# N02: `mpris` served by koompi-shelld

Design: `docs/design/island-2026-11.md` section 5. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 1. Rust. Runs beside N01 (QML, no shared file).
Depends on: the lead has added `koompi-mpris = { path = "mpris" }` under `[workspace.dependencies]` in `shell-services/Cargo.toml` and refreshed `Cargo.lock`. If it is not there, stop and report.

## Goal

The `koompi-mpris` crate exists and nothing runs it. Make it the sixth service `koompi-shelld` offers, so the island's seek bar (N06) and the lyrics service (N05) read one anchored position instead of a three-second `playerctl` poll.

## Files owned

- `shell-services/shelld/**` (`Cargo.toml`, `src/`, `tests/test_shelld.py`, `PROTOCOL.md`)
- `shell-services/mpris/**`, only if the crate needs a small addition to be served (a getter, a `Clone`); no behaviour change to its priority or position rules.

Not yours: `shell-services/Cargo.toml`, `Cargo.lock`, any QML. `services/ShellServices.qml` gains its `mpris` property in N06.

## Evidence (at `6e2a427cd`)

- `shell-services/mpris/src/service.rs`: `MprisState { players, active, reason, poll_rate }`, `MprisService::connect(MprisConfig)`, `read_position`.
- `shell-services/mpris/src/player.rs`: `Player` (bus name, identity, desktop entry, status, metadata, capabilities, `position: PositionCursor`), `PositionCursor { position_us, read_at: Instant, rate, advancing }`.
- `shell-services/shelld/src/services.rs` (404 lines) holds one block per service: `NAME`, `connect`, `watch`, `encode`, `apply`, and a `parse` for its commands. `wire.rs` (472 lines) holds the encoders. Both are near the 600-line cap: put the mpris encoder and command parser in new files.
- `PROTOCOL.md`: "The other five crates get a `service` name here as each is wired up." State is a whole snapshot per change, coalesced inside 100 ms. A service is inert until subscribed.

## Do

1. Add `koompi-mpris.workspace = true` to `shelld/Cargo.toml` and register service `mpris` the way `bluetooth` is registered.
2. **State**, a whole snapshot per change:
   `{ active, reason, players: [{ bus_name, identity, desktop_entry, status, title, artists, album, art_url, url, length_us, track_id, can_play, can_pause, can_go_next, can_go_previous, can_seek, position: { position_us, at_ms, rate, advancing } }] }`.
   `at_ms` is the wall-clock time, Unix milliseconds, of the instant `position_us` was read, so a consumer computes `position_us + (now_ms - at_ms) * 1000 * rate` while `advancing`. Convert the crate's `Instant` at encode time. A field the player does not export is `null`, not a guess.
3. **No heartbeat.** The position is an anchor; the service emits when the crate's state changes (track, status, rate, `Seeked`, a player coming or going) and never on a timer. Check that an encode does not itself move `at_ms` and so make every snapshot look new.
4. **Commands.** `read_position { player }` (one bus `Get`, the result arrives as a `state`). Transport commands (`play_pause`, `next`, `previous`, `seek { player, offset_us }`, `set_position`) only where the crate already has the call; do not write player control the crate lacks. An unknown bus name is `bad_request`.
5. **Availability.** No session bus is `unavailable` with `no_bus`; no players is a healthy state with an empty list.
6. `PROTOCOL.md`: the `mpris` row in the services table with its consumers (`Lyrics`, the island's `MediaClock.qml`), the state object, the commands and their error codes.

## Deletes

Nothing. `MprisController.qml`'s `playerctl` poll stays; retiring it is the D08 migration, not this campaign.

## Tests to add (fail first)

- Rust unit tests beside the encoder and the parser: a paused player encodes `advancing: false`; a command for another service is `unknown_command` here; `seek` without a player is `bad_request`.
- `shell-services/shelld/tests/test_shelld.py`: on a private session bus, start a fixture MPRIS player (the suite has one for `tests/test_media_empty_state.sh`; reuse its shape), `subscribe` to `mpris`, and assert: one `state` naming the player and its title; a `PropertiesChanged` to Paused yields one new `state` with `advancing: false`; ten seconds of playing with no bus traffic yields no `state` line at all; the player quitting yields a `state` with an empty list and `active: null`; `hello.services` lists `mpris`.
- `tests/test_shell_services.sh` still passes.

## Acceptance (the lead re-runs these)

- In `shell-services`: `heavy.sh cargo test -p koompi-shelld -p koompi-mpris` and `heavy.sh cargo build --release --locked -p koompi-shelld` succeed.
- `heavy.sh python3 -I shell-services/shelld/tests/test_shelld.py` passes; the new cases fail on `6e2a427cd`.
- `tests/test_file_length.sh` passes: no Rust file over 600 lines that was not already listed, and `mpris/src/service.rs` (898, listed) has not grown.
- `git diff --stat` shows no change to `shell-services/Cargo.toml`.
- Full suite: no failure that is not in the baseline.

## Screenshots

None. In the report, paste the `state` line for the fixture player and the line after pausing it.

## Out of scope

Any QML. Lyrics. Moving `MprisController.qml` onto this service. Art fetching or decoding.
