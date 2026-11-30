# N02 report: shelld serves koompi-mpris as `mpris`

Worker: Opus, worktree `.claude/worktrees/agent-a5d01703d6f4b8478`.
Branch `worktree-agent-a5d01703d6f4b8478`, base `6f5d3cde9` (checked).
Nothing pushed, merged or deployed. No live-session command was run.

**Report location.** The worktree isolation guard refused my Write to
`/home/userx/workspace/koompi/koompi-desktop/.work/N02-report.md` ("Edit the worktree copy
of this file instead of the shared-checkout path"). Per AGENTS.md I treated that as a stop
and did not route around it. This copy, `/home/userx/.tmp/N02-handoff/N02-report.md`, is
the only one. Copy it into `.work/` if you want it there.

## Commits

```
69fd6aaba shell-services: Cargo.lock records shelld's koompi-mpris edge
ff4911c50 shelld: mpris, the sixth service - the players koompi-mpris follows, with a position anchor the island can count from
6f5d3cde9 shell-services: declare koompi-mpris for the workspace   (base)
```

Last commit: `69fd6aaba2939556e95e92eb3f578367d1c207da`.

The lockfile line is in its own commit, as approved. As a result, `--locked` builds at
the tip (`69fd6aaba`) but not at `ff4911c50` alone: that commit has the Cargo.toml edge
without the lock line. Putting the lock commit first would break `--locked` at that
commit instead. Squash the two on merge if every commit has to build `--locked`.

### Cargo.lock commit (`git show --stat`)

```
commit 69fd6aaba2939556e95e92eb3f578367d1c207da
Author: rithythul

shell-services: Cargo.lock records shelld's koompi-mpris edge

shelld now depends on koompi-mpris, which the workspace already builds,
so the lockfile gains that one dependency line and nothing else: no
version, package or checksum changes. `cargo build --locked` needs it.

Claude-Session: https://claude.ai/code/session_01TKhAEVXL9gzptsA2BnEvBS

 shell-services/Cargo.lock | 1 +
 1 file changed, 1 insertion(+)
```

### Cargo.lock diff

```diff
diff --git a/shell-services/Cargo.lock b/shell-services/Cargo.lock
index 9830f4716..7960319ea 100644
--- a/shell-services/Cargo.lock
+++ b/shell-services/Cargo.lock
@@ -359,6 +359,7 @@ dependencies = [
  "koompi-bluetooth",
  "koompi-brightness",
  "koompi-hyprland",
+ "koompi-mpris",
  "koompi-network",
  "koompi-power",
  "koompi-service",
```

The diff has no version bump, no new package and no checksum.

## What changed

Service commit `ff4911c50`: 8 files, +1170 / -20.

- `shell-services/shelld/Cargo.toml:20`: `koompi-mpris.workspace = true`.
- `shell-services/shelld/src/main.rs` (300 lines). This follows the bluetooth pattern:
  - `:5-6`: `mod mpris; mod mpris_wire;`
  - `:24`: the use line.
  - `:35`: `"mpris"` in `SERVICES`, so `hello.services` lists it.
  - `:50` and `:64`: the jobs slot.
  - `:127`: subscribe.
  - `:157`: unsubscribe.
  - `:183`: set_poll_rate.
  - `:204`: routing.
- `shell-services/shelld/src/proto.rs:137`: `Request::i64`, the integer argument reader.
- `shell-services/shelld/src/mpris.rs` (new, 239 lines):
  - the `MprisCmd` parser;
  - `Mpris`, which implements `Managed`;
  - `forward`, from the crate's watch into shelld's own;
  - `read_position`;
  - 5 unit tests.
- `shell-services/shelld/src/mpris_wire.rs` (new, 360 lines):
  - `View`, `PlayerView` and `Anchor`;
  - the Instant to Unix ms memo;
  - the `read_position` overlay;
  - `encode`;
  - 7 unit tests.
- `shell-services/shelld/tests/mpris_player.py` (new, 142 lines): a Gio fixture player.
  - It owns `org.mpris.MediaPlayer2.fixture` on the session bus it is given.
  - It takes `pause`, `play` and `quit` on stdin.
  - It answers `Position`, `PlayPause`, `Seek` (and emits `Seeked`), `Next` and `Previous`.
  - It exits on its own after 120 s.
- `shell-services/shelld/tests/test_shelld.py` (916 lines; `*/tests/*` is exempt from the cap).
  - The 14 existing cases move unchanged into `SEAT_TESTS`.
  - The new `test_mpris_on_a_private_session_bus` re-runs this file with `--mpris` under `dbus-run-session --config-file=tests/private-bus.conf`. It uses a `mkdtemp` `XDG_RUNTIME_DIR` (mode 700) and unsets `DBUS_SESSION_BUS_ADDRESS`, `HYPRLAND_INSTANCE_SIGNATURE`, `WAYLAND_DISPLAY` and `DISPLAY`. The child runs `MPRIS_TESTS`.
- `shell-services/shelld/PROTOCOL.md`:
  - `:29`: the services row. Consumers are the island's `MediaClock.qml` and `Lyrics`.
  - `:47`: the crate's events broadcast is not on the wire.
  - `:162`: mpris and `set_poll_rate`.
  - `:275` `### mpris commands`: the table, `player`, `read_position`, the `set_position` guard, what transport `ok` means, the error codes, and the calls not offered.
  - `:643` `## mpris state`: the state, `active`, availability, the player object, the null rules, the position object, the interpolation formula, the clamp, no heartbeat, stable `at_ms`, and the wall clock across suspend.

Nothing was deleted. The 20 removed lines are:
- the `SERVICES` one-liner, now a list;
- three PROTOCOL sentences that now include mpris ("other five crates" became "four");
- the inline test tuple in `main()`, now `SEAT_TESTS`.

Not touched:
- `shell-services/Cargo.toml` (`git diff 6f5d3cde9 HEAD` on it is empty);
- `shell-services/mpris/**` (`mpris/src/service.rs` is still 898 lines);
- any QML.

There are no `Translation.tr` strings, because there is no UI. There are no screenshots, because nothing is drawn.

## How it works

- **Connect.** `connect` calls `MprisService::connect`, then subscribes to the crate's watch. A spawned `forward` task folds each crate `MprisState` into shelld's own `watch::Sender<View>` with `send_if_modified`. The actor watches that.
- **What counts as a change.** `View` holds only what the wire carries. A volume change, or metadata the crate could not decode, compares equal and emits nothing.
- **`at_ms`.** The crate's `PositionCursor.read_at` is an `Instant`. The first time shelld sees a cursor, it converts it once, as `SystemTime::now() - (Instant::now() - read_at)`. It keeps the result beside the cursor in `Anchor { .., source }`. The anchor holds while `source == player.position`, so a re-encode or a `get_state` never moves `at_ms`.
- **`read_position`.**
  1. It calls the crate's `read_position`, which is one `Get`.
  2. It stamps `SystemTime::now()`.
  3. It lays the answer over the anchor with `View::reanchor`, but only if the crate's cursor is still the one the request started from.

  If the crate took a newer anchor in between, the answer is dropped. Otherwise the answer holds until the crate re-anchors. The crate is unchanged.
- **Bus loss.** When the crate's watch closes, `forward` ends and sets `View.lost`. `healthy()` then returns false, so the actor emits `unavailable` with `disconnected` and reconnects with backoff.

  I checked this by hand with a probe inside `dbus-run-session`. It killed only that session's own `dbus-daemon`, found as a sibling by PID. The probe is `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/bus-loss-probe.sh`. Output:

  ```
  {"message":"mpris stopped answering","reason":"disconnected","service":"mpris","type":"unavailable"}
  {"error":"unavailable","id":2,...}
  ```

  The automated suite does not cover this case.

## Acceptance results

Every run went through `.work/tools/heavy.sh`, with `--target-dir <worktree>/shell-services/target` and `HYPRLAND_INSTANCE_SIGNATURE` unset.

### `cargo test --locked -p koompi-shelld -p koompi-mpris`: exit 0

```
     Running unittests src/lib.rs (shell-services/target/debug/deps/koompi_mpris-c4e099f3675920e3)
test result: ok. 26 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.11s
     Running unittests src/main.rs (shell-services/target/debug/deps/koompi_shelld-1dddffb77c8ab204)
test result: ok. 37 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
   Doc-tests koompi_mpris
test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
```

There are 12 new unit tests, and all pass:

```
mpris::tests::a_seek_without_a_player_is_bad_request
mpris::tests::a_command_meant_for_another_service_is_unknown_here
mpris::tests::a_seek_may_go_back
mpris::tests::set_position_wants_a_track_path_and_a_position_inside_the_track
mpris::tests::a_position_that_is_not_an_integer_is_bad_request
mpris_wire::tests::a_paused_player_encodes_advancing_false
mpris_wire::tests::at_ms_is_when_the_cursor_was_read_not_when_it_was_seen
mpris_wire::tests::an_unmoved_cursor_keeps_its_at_ms_however_late_it_is_encoded
mpris_wire::tests::a_change_the_wire_does_not_carry_is_not_a_change
mpris_wire::tests::a_read_holds_until_the_crate_takes_a_new_anchor
mpris_wire::tests::a_read_that_lost_the_race_to_a_new_crate_anchor_is_dropped
mpris_wire::tests::a_field_the_player_does_not_export_is_null
```

### `cargo build --release --locked -p koompi-shelld`: exit 0

```
   Compiling koompi-mpris v0.1.0 (.../shell-services/mpris)
   Compiling koompi-shelld v0.1.0 (.../shell-services/shelld)
    Finished `release` profile [optimized] target(s) in 54.47s
```

### `python3 -I shell-services/shelld/tests/test_shelld.py`

**Before.** I built the base `6f5d3cde9` binary separately and ran the new test file against it. Exit 1. The 14 existing cases passed; the mpris cases failed:

```
test_mpris_on_a_private_session_bus
test_mpris_with_no_player_is_a_state_not_an_outage
  FAIL hello.services lists mpris
  FAIL subscribe mpris is accepted
  FAIL a bus with no player is a state with an empty list (got None)
test_mpris_without_a_session_bus_is_unavailable_no_bus
  FAIL no session bus is unavailable with no_bus (got None)
test_mpris_follows_the_player_and_never_ticks
  ok   the fixture player took its name on the private bus
  FAIL subscribe mpris is accepted
  FAIL one state answers the subscribe (got 0)
  FAIL the state names the fixture player
7 checks failed
  FAIL the mpris cases passed on a private session bus (exit 1)
1 checks failed
```

**After.** Release binary at the tip. Exit 0. All 14 existing cases pass, and so do the mpris cases:

```
test_mpris_on_a_private_session_bus
test_mpris_with_no_player_is_a_state_not_an_outage
  ok   hello.services lists mpris
  ok   subscribe mpris is accepted
  ok   a bus with no player is a state with an empty list (got {'serial': 1, 'service': 'mpris', 'state': {'active': None, 'players': [], 'reason': 'nothing'}, 'type': 'state'})
test_mpris_without_a_session_bus_is_unavailable_no_bus
  ok   no session bus is unavailable with no_bus (got {... 'reason': 'no_bus', 'service': 'mpris', 'type': 'unavailable'})
test_mpris_follows_the_player_and_never_ticks
  ok   the fixture player took its name on the private bus
  ok   subscribe mpris is accepted
  ok   one state answers the subscribe (got 1)
  ok   the state carries the player's title
  ok   the state carries the artists as a list
  ok   the only player is the active one
  ok   a playing player's anchor advances
  ok   at_ms is wall-clock Unix milliseconds
  ok   ten seconds of playing with no bus traffic emit no state (got 0)
  ok   encoding an unchanged anchor again does not move it (got [{'advancing': True, 'at_ms': 1796050048885, 'position_us': 42014404, 'rate': 1.0}, {'advancing': True, 'at_ms': 1796050048885, 'position_us': 42014404, 'rate': 1.0}])
  ok   a PropertiesChanged to Paused yields one state (got 1)
  ok   a paused player's anchor does not advance
  ok   read_position is accepted
  ok   read_position arrives as one state carrying a fresh anchor (got {'advancing': False, 'at_ms': 1796050060177, 'position_us': 52157387, 'rate': 1.0})
  ok   seek is accepted
  ok   the player's Seeked arrives as the new anchor (got {'advancing': False, 'at_ms': 1796050060829, 'position_us': 57157387, 'rate': 1.0})
  ok   seek  answers bad_request (got bad_request)
  ok   read_position org.mpris.MediaPlayer2.nobody answers bad_request (got bad_request)
  ok   set_position org.mpris.MediaPlayer2.fixture answers bad_request (got bad_request)
  ok   set_profile  answers unknown_command (got unknown_command)
  ok   the player quitting leaves an empty list and no active player (got {'active': None, 'players': [], 'reason': 'nothing'})
koompi-shelld conformance passed
  ok   the mpris cases passed on a private session bus (exit 0)
koompi-shelld conformance passed
```

### State lines from the fixture player

Playing, the subscribe's state:

```
{"serial": 1, "service": "mpris", "state": {"active": "org.mpris.MediaPlayer2.fixture", "players": [{"album": null, "art_url": null, "artists": ["Fixture artist"], "bus_name": "org.mpris.MediaPlayer2.fixture", "can_go_next": false, "can_go_previous": false, "can_pause": true, "can_play": true, "can_seek": true, "desktop_entry": "fixture", "identity": "Fixture Player", "length_us": 180000000, "position": {"advancing": true, "at_ms": 1796050048885, "position_us": 42014404, "rate": 1.0}, "status": "playing", "title": "Fixture track", "track_id": "/org/koompi/fixture/track/1", "url": null}], "reason": "only"}, "type": "state"}
```

Paused, the one state after `PropertiesChanged` to Paused:

```
{"serial": 4, "service": "mpris", "state": {"active": "org.mpris.MediaPlayer2.fixture", "players": [{"album": null, "art_url": null, "artists": ["Fixture artist"], "bus_name": "org.mpris.MediaPlayer2.fixture", "can_go_next": false, "can_go_previous": false, "can_pause": true, "can_play": true, "can_seek": true, "desktop_entry": "fixture", "identity": "Fixture Player", "length_us": 180000000, "position": {"advancing": false, "at_ms": 1796050059028, "position_us": 52157387, "rate": 1.0}, "status": "paused", "title": "Fixture track", "track_id": "/org/koompi/fixture/track/1", "url": null}], "reason": "only"}, "type": "state"}
```

Notes on these lines:
- The paused state is serial 4 because serials 2 and 3 went to the two `get_state` calls that check `at_ms` holds still.
- The 10 s of playing between the two emitted nothing.
- `can_go_next` and `can_go_previous` are false because the fixture exports them false.

### `tests/test_file_length.sh`: exit 0

```
ok: 1057 files under cap, 29 allow-listed and not grown
```

### `tests/test_shell_services.sh`: exit 1, the baseline audiod failure only

```
--- 12 members
ok   structure: members, no cross-crate deps, no subprocesses
--- cargo tree
ok   no toolkit, windowing, drawing or http dependency in the tree
--- cargo test
     302 passed, 0 failed, 21 ignored
--- cargo clippy
ok   workspace builds, tests and lints clean
--- shelld conformance
koompi-shelld conformance passed
--- zig build
build.zig:11:7: error: no field named 'ReleaseSafe' in enum 'lang.Optimize'
    ) orelse .ReleaseSafe;
      ^~~~~~~~~~~~~~~~~~~
...
FAIL: audiod does not build
```

Everything up to and including shelld conformance passes, including clippy `-D warnings` on the workspace. The failure is the zig 0.17.1 `.ReleaseSafe` audiod build from BACKLOG's baseline. I did not touch audiod.

### Full suite: `env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`

The suite ran through heavy.sh at the tip. It exited 1, and the only failures are the two audiod ones.

```
==> test_zig_menu_cleanup_migration.sh
  ok test_zig_menu_cleanup_migration.sh

230 passed, 2 skipped, 2 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh
```

Compared with the baseline (229 passed, 2 skipped, 3 failed):
- Both failures end in `FAIL: audiod does not build`, the zig `.ReleaseSafe` error.
- In `test_shell_services.sh`, every step before the zig step prints ok: structure, cargo tree, cargo test (302 passed), clippy and shelld conformance.
- `test_overview_tiling.sh`, the known flake, passed this time.
- No failure falls outside the baseline.

The worktree was clean after the run.

## Deviations and decisions

1. **Cargo.lock** changes by one line. It is approved and in its own commit; see Commits for the `--locked` note.
2. **`status`** is lowercase: `playing`, `paused` or `stopped`.
3. **`reason`** is a token: `nothing`, `pinned`, `only`, `playing` or `most_recently_active`. The crate's `Display` sentences are for logs, so I did not use them. `pinned` is documented as reserved, since nothing on the wire pins.
4. **`artists`** is always an array, `[]` when the player names none, never null.
5. **`identity`** falls back to the bus-name suffix, which is the crate's rule, so it is never null.
6. **`desktop_entry` and the string metadata fields** are null for nothing or an empty string.
7. **`set_position`** requires `track_id`, which MPRIS `SetPosition` needs. A `track_id` that is not an object path, or a negative `position_us`, is `bad_request`. The crate's `seek_to` is not used.
8. **Error codes.**
   - `bad_request` covers a missing player, a player not in shelld's current view, missing or non-integer arguments, a bad `track_id`, and a negative position.
   - `rejected` covers every failed player call. That includes `read_position` to a player with no `Position`: the crate calls that `Unavailable`, which would read as the service being down.
   - `unknown_command` covers any other cmd, including another service's.

   The unknown-player check uses shelld's live view, which can be up to one debounce window (100 ms) newer than the last emitted `state`.
9. **Calls not offered.** The crate also has play, pause, stop, volume, loop, shuffle, rate, raise, quit and pin-active. They wait for a consumer; PROTOCOL says so.
10. **No `shadowed` field.** A shadowed player stays in `players` and is never `active`; PROTOCOL says so.
11. **The crate's events broadcast is not forwarded.** It covers a track that starts and ends between two snapshots. PROTOCOL notes it is not on the wire yet.
12. **No `set_poll_rate` for mpris.** The crate's only timed wait takes the rate at connect. The command still answers `ok`, as it does for the other services.
13. **`can_*` fields.** The design sketch in section 5 omits them; the job file lists them. I followed the job file.

## For N05 (Lyrics)

- Use `position` exactly as PROTOCOL `## mpris state` defines it.
  - While `advancing`, the position is `position_us + (Date.now() - at_ms) * 1000 * rate`. Otherwise it is `position_us`.
  - Clamp the result to `0..length_us`.
- An unchanged anchor keeps an identical `at_ms`, so comparing `position` objects tells a new anchor from an old one.
- There is no heartbeat. Drive line changes from your own clock, and send `read_position` after a resume or when the interpolation looks wrong.
- The `read_position` overlay and the memoised `at_ms` live in shelld's `mpris_wire::View`, not in the crate. A Rust consumer inside shelld that wants the wire's anchor should follow `Mpris`'s view, not the crate's `MprisState`.

## Left undone

- **`.work/N02-report.md` was not written.** The worktree guard refused it; see the top of this report.
- **`test_shell_services.sh` still fails on the audiod zig build.** This is the baseline, and I was told not to fix it.
- **Bus loss (`disconnected`) is not in the automated suite.** Only the manual probe above checks it. Killing the bus from inside `test_shelld.py` would need the child to find and kill its own dbus-daemon, and I kept that out of the suite.
