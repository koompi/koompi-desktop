# N05 report: koompi-lyrics, served by koompi-shelld as `lyrics`

Branch `worktree-agent-a014d2c8a298996e7`, base `a11b17b45` (checked first, matched).
Last commit `e76cd1ce094f984038e1ca84cec1fe3d8135e820`.

| commit | what |
|---|---|
| `0f4a95650` | `koompi-lyrics`: parser, sidecar, cache, consented fetch, service task, crate tests |
| `7f324e881` | `shelld`: the `lyrics` service, the shared mpris `Bus`, PROTOCOL.md, fixture + conformance cases |
| `e76cd1ce0` | `Cargo.lock`: only `koompi-lyrics`'s dependency list and shelld's `koompi-lyrics` edge (8 lines, shown below) |

Not pushed, merged or deployed. Nothing ran against the live session. Every cargo run and
both suites went through `.work/tools/heavy.sh`. Every mpris and lyrics case ran on a
private bus (`dbus-run-session --config-file=tests/private-bus.conf`, own
`XDG_RUNTIME_DIR` 0700). `git stash` was not used. `shell-services/Cargo.toml` is unchanged.

## Results

**`heavy.sh cargo test --locked -p koompi-lyrics -p koompi-shelld`**: exit 0.
- `lyrics/tests/lrc.rs`: 11 passed
- `lyrics/tests/online.rs`: 9 passed
- `lyrics/tests/service.rs`: 8 passed (1.21 s)
- `lyrics/tests/track.rs`: 13 passed
- shelld unit tests: 41 passed, including 4 new in `shelld/src/lyrics.rs`

**`heavy.sh cargo build --release --locked -p koompi-shelld`**: exit 0, `Finished release profile [optimized] in 58.96s`.

**`heavy.sh cargo clippy -p koompi-lyrics -p koompi-shelld --all-targets -- -D warnings`**: clean. The workspace-wide run inside test_shell_services.sh is clean too.

**`test_shelld.py`** (`SHELLD=shell-services/target/debug/koompi-shelld`): `koompi-shelld conformance passed`, exit 0, 197 ok, 0 FAIL. The 5 new cases add 56 checks, all in the private-bus run:
- `test_lyrics_with_no_player_is_none_and_commands_need_a_track`
- `test_lyrics_without_a_session_bus_is_unavailable_like_mpris`
- `test_lyrics_wait_for_consent_and_a_lookup_runs_once`
- `test_lyrics_from_a_sidecar_follow_the_position`
- `test_mpris_and_lyrics_share_one_session_bus_connection`

**New cases before and after.** I built the base tree with `git archive a11b17b45` into scratch and ran the same new test_shelld.py against that binary: `17 checks failed`, private-bus run exit 1. Examples: `FAIL hello.services lists lyrics`, `lookup answers bad_request (got unknown_service)`, `FAIL a lyrics state answers the subscribe`, `FAIL lyrics keeps following the player with mpris unsubscribed`. N02's 21 mpris checks still pass on base with the extended fixture, so the fixture's defaults are unchanged. On this branch all pass.

**No network.** I reran both `cargo test --locked --offline -p koompi-lyrics -p koompi-shelld` and test_shelld.py inside `unshare --map-current-user --net`, where `ip -brief link` shows only `lo DOWN` and there is no route. Both exited 0 (`test_shelld.py (no network) exit=0`, 0 FAIL). Every fetch in a test goes through `KOOMPI_LYRICS_FETCH`:
- crate tests: a `#!/bin/sh` stub under `CARGO_TARGET_TMPDIR`
- test_shelld.py: a `FetchStub`
- every `Daemon()` in test_shelld.py defaults to `KOOMPI_LYRICS_FETCH=false` and a private `XDG_CACHE_HOME` it removes on close, the seat tests' daemons included

**`tests/test_file_length.sh`**: `ok: 1058 files under cap, 29 allow-listed and not grown`. Largest new file: `lyrics/src/service.rs`, 514 lines.

**`tests/test_shell_services.sh`**: fails only at the audiod zig build, as at baseline.
```
ok   structure: members, no cross-crate deps, no subprocesses
ok   no toolkit, windowing, drawing or http dependency in the tree
--- cargo test
     347 passed, 0 failed, 21 ignored
ok   workspace builds, tests and lints clean
--- shelld conformance
koompi-shelld conformance passed
--- zig build
build.zig:11:7: error: no field named 'ReleaseSafe' in enum 'lang.Optimize'
FAIL: audiod does not build
```

**`grep -rn 'lrclib' --exclude-dir=target shell-services`**: the host is in one place, `lyrics/src/online.rs:18: pub const ENDPOINT: &str = "https://lrclib.net/api/get";`. The other hits are the source name `"lrclib"`:
- `service.rs:64`
- PROTOCOL.md's `source` rows
- one test assertion

`grep -rn 'lrclib\.net' --exclude-dir=target shell-services` gives exactly that one line. Without `--exclude-dir=target` the grep also matches compiled binaries under `target/`.

**Full suite**: see the end of this file.

## State lines

`needs_consent`, the first state after `subscribe` (fixture paused on Song A, stub not run):
```
{"serial": 1, "service": "lyrics", "state": {"index": -1, "lines": [], "source": null, "status": "needs_consent", "synced": false, "track": {"artist": "Artist A", "bus_name": "org.mpris.MediaPlayer2.fixture", "length_us": 200000000, "title": "Song A"}}, "type": "state"}
```
After `lookup`: the stub ran once and was sent `track_name=Song A`, `artist_name=Artist A`, `album_name=Album A`, `duration=200` and the endpoint. The test printed the Khmer escaped; the text is `ខ្ញុំស្រលាញ់អ្នក`.
```
{"serial": 2, "service": "lyrics", "state": {"index": 0, "lines": [{"t_ms": 0, "text": "ខ្ញុំស្រលាញ់អ្នក"}, {"t_ms": 5000, "text": "second line"}], "source": "lrclib", "status": "online", "synced": true, "track": {"artist": "Artist A", "bus_name": "org.mpris.MediaPlayer2.fixture", "length_us": 200000000, "title": "Song A"}}, "type": "state"}
```
Two consecutive line changes, from the sidecar `song one.lrc` in a folder named `ចម្រៀង my music`, playing on from a `Seeked` to 0:
```
{"serial": 5, "service": "lyrics", "state": {"index": 1, "lines": [{"t_ms": 0, "text": "ខ្ញុំ"}, {"t_ms": 1500, "text": "two"}, {"t_ms": 3000, "text": "three"}], "source": "sidecar", "status": "local", "synced": true, "track": {"artist": "Artist S", "bus_name": "org.mpris.MediaPlayer2.fixture", "length_us": 200000000, "title": "Song S"}}, "type": "state"}
{"serial": 6, "service": "lyrics", "state": {"index": 2, "lines": [{"t_ms": 0, "text": "ខ្ញុំ"}, {"t_ms": 1500, "text": "two"}, {"t_ms": 3000, "text": "three"}], "source": "sidecar", "status": "local", "synced": true, "track": {"artist": "Artist S", "bus_name": "org.mpris.MediaPlayer2.fixture", "length_us": 200000000, "title": "Song S"}}, "type": "state"}
```
The same case also checks:
- each line change is the one state since the last
- paused, nothing comes for 2.5 s
- `at 0` (a `Seeked`) gives index 0
- the stub never ran, even with `online` true
- after `unsubscribe`, `lookup` is `not_subscribed` and no state comes as the position passes line 1

## LRCLIB, from its own documentation (lrclib.net/docs)

What I relied on, quoted:
- `GET /api/get`: "Attempt to find the best match of lyrics for the track. You must provide the track title and the artist name. Providing the album name and the track's duration in seconds is recommended and improves the matching precision."
- Parameters: `track_name` (required, string), `artist_name` (required, string), `album_name` (optional, "Name of the album (recommended)"), `duration` (optional, number, "Track's duration in seconds (must be between 1 and 3600)"). "The provided `duration` is crucial ... ±2 seconds".
- "If no match is found, the API returns `404 Not Found`." The body is `{"message":"Failed to find specified track","name":"TrackNotFound","statusCode":404}`.
- 200 response fields include `instrumental`, `plainLyrics` (string or null) and `syncedLyrics` (string or null, LRC-formatted).
- "We require you to identify your client in requests. Set the `User-Agent` header with your application's name, version, and a link to its homepage or project page, or an email address".
- Errors: 400 ValidationError, 429 RateLimitExceeded (with Retry-After), 500, 503. "Always check the status code and `Content-Type` before assuming the body is JSON."

How the code uses it:
- `duration` is sent only when the length rounds to 1..3600 s.
- Synced lyrics are preferred, then plain.
- An instrumental, or a 200 with neither field filled, is `not_found` and remembered for a week, like a 404.
- Every other status, 429 included, is `offline` and not cached.
- curl runs with `-q --silent --proto =https --max-time 10 --max-filesize 4MiB --user-agent <UA> --header "Accept: application/json" --write-out "\n%{http_code}" --get --data-urlencode name=value ... ENDPOINT`. `-q` comes first so no `.curlrc` applies. `--data-urlencode name=value` never reads a value as `@file`, because the names contain no `@`.

## Deviations, and things the lead or N08 should know

1. **Album.** Design section 8 and N08's wording say "Sends the title, artist and length to lrclib.net". The job says "the album if known", and I followed the job, so `album_name` is sent when the player names an album. Either N08's line should name the album, or the album should be dropped (one `if let` in `online::args` plus a test line). This is a design/job disagreement, so it is the lead's call.
2. **User-Agent.** The job says "generic user agent", but LRCLIB requires the client to identify itself. The UA is `koompi-lyrics/0.1.0 (https://github.com/koompi/koompi-desktop)`: a compile-time constant, the same on every install, with nothing about the machine or the user. A test pins the exact string.
3. **`online` resets to false** whenever the service starts: at subscribe, and on reconnect after `unavailable`. This fails closed. PROTOCOL.md tells the consumer to send `configure` after every `subscribe` and again on the first `lyrics` state after an `unavailable`. N08's job file only says "on subscribe and on every change", so N08 needs the reconnect case added.
4. **Shared connection.** `shelld/src/mpris.rs` now holds a process-wide `Weak<Bus>`. A `Bus` is one `MprisService`, the view and the anchors. `mpris` and `lyrics` each hold an `Arc` to it, so subscribing both opens one session-bus connection, and the last unsubscribe closes it. Both behaviours are proved by counting the daemon's unique names on the private bus (`GetConnectionUnixProcessID`). With no bus, lyrics fails to connect with the same error as mpris, so it gets the same `unavailable` reason. Bus loss ends lyrics' follow task, which closes the crate's watch, and the actor reports `disconnected` and reconnects.
5. **Semantics I chose where the job was silent.** All of these are written into PROTOCOL.md.
   - `lookup` on `local`, `cached`, `online` or `searching` is a no-op `ok`.
   - On `needs_consent`, `not_found` or `offline`, `lookup` fetches, even past a cached not-found.
   - `lookup` on a track without both title and artist is `bad_request`.
   - `configure` needs no track.
   - `forget` deletes `<key>.lrc` and `<key>.none`, then resolves again: the sidecar, else a refetch if `online` is true, else `needs_consent`.
   - A track with neither title nor url is `none`, with `track` null.
   - A track with no `.lrc` and no title+artist is `not_found`.
   - The not-found marker is `<key>.none`, holding Unix seconds. A marker dated in the future is ignored.
   - A track change or unsubscribe kills the curl in flight (`kill_on_drop`). A crate test proves the process is gone.
   - A command's resulting state is published before its reply.
6. **`index` timing.** It lags a line's start by up to the 100 ms debounce. Plain lyrics always have `index` -1. Every line change re-sends `lines`, per the snapshot rule.
7. **Fixture.** `shelld/tests/mpris_player.py` gained an optional argv[1] JSON track and the stdin commands `track {json}` and `at <position_us>`. Its defaults are unchanged.

## Cargo.lock diff (the whole of commit e76cd1ce0)
```
 name = "koompi-lyrics"
 version = "0.1.0"
+dependencies = [
+ "koompi-service",
+ "serde",
+ "serde_json",
+ "thiserror",
+ "tokio",
+]
...
  "koompi-hyprland",
+ "koompi-lyrics",
  "koompi-mpris",
```
No version, package or checksum changed.

## Full suite

`heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`, on this branch at `e76cd1ce0`:
```
==> test_zig_build_abort.sh
  ok test_zig_build_abort.sh
==> test_zig_menu_cleanup_migration.sh
  ok test_zig_menu_cleanup_migration.sh

230 passed, 2 skipped, 2 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh
exit=1
```
The baseline was 229 passed, 2 skipped, 3 failed. Both failures here are in the baseline and both are the audiod zig 0.17 build: `FAIL: audiod does not build`, `no field named 'ReleaseSafe' in enum 'lang.Optimize'`. The baseline's third failure, the `test_overview_tiling.sh` flake, passed this run. No new failures.

## Left undone

Nothing in the job. Not verified on the live desktop: this is a repository pass only.
