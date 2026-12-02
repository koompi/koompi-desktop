# N08 report: the lyrics column and its consent

**Read this first.** On the committed tree, `test_island_lyrics.sh` fails 3 of its 39 checks. All 3 are the reconnect case.

- **The cause.** `ShellServices.qml` writes `outages` (and `wanted`) by changing the object and then assigning it to itself. On Qt 6.12 that self-assignment does not notify bindings or `Connections` on other objects. So `Lyrics` never sees an outage begin or end.
- **The fix.** You approved it and I made it in the working tree. Then the auto-mode classifier refused the command that put it back after the fail-without run. You ruled that neither of us applies it. It is in `/home/userx/.tmp/N08-handoff/shellservices-outages.patch` and is not in any commit.
- **The with-fix run was never made: not on the committed tree, and not on any tree.** I have no run in which the reconnect checks pass. That the fix makes them pass is inferred from the Qt proof below, not observed.
- Details are in "The outages bug".

## Branch, commits, files

- Worktree: `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a00daa77fb2c0c74a`
- Branch: `worktree-agent-a00daa77fb2c0c74a`, cut from `dev` at `4bb2c65e7`. `git diff --stat c099ea319 4bb2c65e7` touches only `.work/` (the N06 report, this brief, `hyprshot.sh`), so the code is wave 3's `c099ea319`. Not pushed, not merged.
- Commits, oldest first:
  1. `3d3426df3` island: lyrics beside Now Playing, and the consent to look them up. Its message says the three reconnect checks fail on that commit until `outages` is assigned a fresh object, which that commit does not contain.
  2. `69f2d089b` settings: Privacy has a switch for looking up lyrics online.
  3. `a596eaaef` island: the lookup button stays readable while it is disabled. This fixes what the light `searching` shot showed; see "Screenshots".
  4. `74d3e55b3` docs: the island's design says what is built and what was checked.
- `git diff --stat 4bb2c65e7..HEAD`: 15 files changed, 1007 insertions, 11 deletions.
- `git status --short` is empty. The shapes submodule's files were copied in from the main checkout (without `.git`) and are not committed.

| File | Change |
| --- | --- |
| `services/Lyrics.qml` | new singleton, 101 lines |
| `services/ShellServices.qml` | `lyrics` property, its `state` branch, cleared in `unsubscribe` beside `mpris` and on daemon restart (+6 −2). **No outages fix.** |
| `island/pages/MediaPage.qml` | the column and the ask row placed beside or under the track; width, height, the `L` key, `Lyrics.hold` |
| `island/pages/media/MediaTrack.qml` | `LyricsToggle` on the art and title row (+5), nothing else |
| `island/pages/media/LyricsColumn.qml` | new: the synced or plain lines and the source footer |
| `island/pages/media/LyricsLines.qml` | new: three lines in sight, the current one lit, slide or swap, click to seek |
| `island/pages/media/LyricsPlain.qml` | new: untimed lyrics, scrolled by hand, nothing lit |
| `island/pages/media/LyricsAsk.qml` | new: the compact row for `needs_consent`, `searching`, `not_found` and `offline` |
| `island/pages/media/LyricsCheck.qml` | new: the "Always look up" box |
| `island/pages/media/LyricsToggle.qml` | new: show or hide for the session |
| `modules/settings/PrivacyConfig.qml` | one row under AI features (+19) |
| `docs/design/island-2026-11.md` | status line; section 11 |
| `docs/navigation.md`, `docs/manual/05-the-strip-along-the-top.md` | one sentence each |
| `tests/test_island_lyrics.sh` | new, 456 lines |

The QML paths are under `dots/.config/quickshell/koompi/`, and `island/` is `modules/koompi/island/`. Line counts:
- `Lyrics.qml` 101;
- `LyricsAsk` 76, `LyricsCheck` 49, `LyricsColumn` 57, `LyricsLines` 94, `LyricsPlain` 37, `LyricsToggle` 44;
- `MediaPage` 118, `MediaTrack` 138.

## What changed and where

### `services/Lyrics.qml`

It follows `MediaClock`'s pattern.

**Holders and the subscription**
- `hold(who, on)` keeps a map of holders.
- `wanted` is `island.lyrics.enable && holders`. When `wanted` turns on, it subscribes to `lyrics`. When it turns off, it calls `ShellServices.unsubscribe("lyrics")`.

**Configure** sends `{online: island.lyrics.online}`. It goes out:
- on subscribe, when the daemon is ready, or else on the first `lyrics` state;
- on every change of `island.lyrics.online` while wanted;
- on the first `lyrics` state after an outage or a daemon restart. A `_stale` flag is set by `onOutagesChanged`, when an outage exists, and by `onReadyChanged` on loss.

shelld resets `online` to false on every subscribe and reconnect, so consent fails closed.

**What it exposes**
- `state`: `ShellServices.lyrics` while wanted and while there is no lyrics outage, else null.
- `status`, `synced`, `lines`, `index`, `source`.
  - `lines` goes through a JSON key, so the list keeps its delegates when shelld re-sends the same lines with a new index.
- `face`: one of three values.
  - `"lines"` for `local`, `cached` and `online`;
  - `"ask"` for `needs_consent`, `searching`, `not_found` and `offline`;
  - `""` otherwise.
- `matches(player)`: the state's `track.bus_name === player.dbusName`. `shown(player)` is `face` when it matches, else `""`.
- `lookup()` and `forget()` send the `lyrics` commands. Nothing in the QML fetches.
- `hidden`: the toggle's choice for as long as the shell runs. The config is not touched.

### The page (`MediaPage.qml`) and its parts

**`MediaPage.qml`**
- `opened()` and `closed()` call `Lyrics.hold("page", on)` beside `MediaClock`'s, and `Component.onDestruction` releases both.
- `lyrics` is `Lyrics.shown(NowPlaying.player)`, or `""` when nothing is live or the column is hidden.
- **Beside or under.** The column sits beside when `lyrics === "lines"` and the cap (`maxWidth`) is at least `40 em`.
  - Beside, the page is `40 em` wide: 640 px at the default size, which is the design's 660 less the island's padding. The track keeps `26 em` and the column takes the rest after `spacing.large`.
  - Otherwise the column, or the ask row, stacks under the track and the page keeps `26 em`.
  - The column and the ask row fade on `elementMoveFast`. The island's own resize does the rest.
- `L` toggles `Lyrics.hidden`, only while there is something to hide. It does not collide with Space, N or P.

**The parts**
- `LyricsLines.qml`: three lines in sight, the current one centred.
  - The lit line is the title face at `large` in `colOnLayer0`. The others are the main face at `small` in `colSubtext`, and lines more than one away fade to 0.
  - A line wraps to two lines and then elides.
  - The list's `y` moves on `elementMove`, so Reduce Motion swaps it.
  - Before the first line, an empty slot stands in for it.
  - A timed line with no words shows "♪".
  - Clicking a nearby timed line emits `seek(t_ms)` when seekable. The page then sets `NowPlaying.player.position = t_ms / 1000`, only when `canSeek` and `Lyrics.matches(NowPlaying.player)`.
- `LyricsPlain.qml`: for `synced` false. A hand-scrolled text with nothing lit, as tall as the synced list.
- `LyricsColumn.qml`: one or the other, then a footer in `colSubtext`. The footer reads "From a file beside the song", "Saved on this computer" or "From lrclib.net", plus "Not timed" when untimed.
- `LyricsAsk.qml`: one compact row under the player.
  - The message: "No lyrics on this computer", "No lyrics found" or "Could not reach lrclib.net".
  - The button: an `IslandPill` reading "Look up online", or "Try again" when offline, which sends one `lookup`.
  - "Always look up" (`LyricsCheck`), which flips `island.lyrics.online`.
  - The line "Sends the title, artist, album and length to lrclib.net", shown for `needs_consent` and `searching`.
  - While searching, a `ThinkingIndicator` shows and the pill is disabled. Since `a596eaaef` it is also drawn as a plain pill: `primary: !searching`.
  - `not_found` has nothing to press. Neither `not_found` nor `offline` sends anything by itself.
- `LyricsToggle.qml`: on the art and title row, visible while `Lyrics.shown(player) !== ""`.
  - On, a filled icon on a tinted disc. Off, an outline icon on nothing.
  - The tip is "Hide lyrics" or "Show lyrics", and the accessible name is "Lyrics".
- `LyricsCheck.qml`: when ticked, the box is filled and carries a check, so the state is not told by colour alone.

### `ShellServices.qml`

This commit has only the lyrics lines:
- `property var lyrics: null`;
- `unsubscribe()` clears `root[service]` for `mpris` or `lyrics`;
- the `state` branch: `root.lyrics = root.wanted.lyrics ? payload.state : null`;
- `root.lyrics = null` beside `mpris` when the daemon stops.

The file is otherwise HEAD.

### Settings, Privacy (`PrivacyConfig.qml`)

One row under "AI features", built the same way:
- a `ConfigSwitch` named "Look up song lyrics online", with the `lyrics` icon, bound to `island.lyrics.online`;
- under it, at `smaller` in `colSubtext`: "Sends the title, artist, album and length of the song to lrclib.net".

### Docs

- `docs/navigation.md`, after the MediaClock line, says:
  - lyrics are shelld's `lyrics`, subscribed only while the page shows and `island.lyrics.enable` is on;
  - the column sits beside the player, or under it on a narrow screen, and a click on a line seeks there;
  - the ask row offers "Look up online" and "Always look up" (`island.lyrics.online`, also Settings, Privacy);
  - `L` or the button by the title hides them for the session.
- `docs/manual/05-the-strip-along-the-top.md`, after the two-players line: one sentence for users. It says that lrclib.net receives nothing until you press Look up online or tick Always look up.
- `docs/design/island-2026-11.md`:
  - **Status:** "built in the repository by N01 to N08, 2026-12-01, from base commit `6e2a427cd` on `dev`. Checked headless, not on the live desktop."
  - **Section 11:**
    - The `JsonObject` point is now verified: N01's `hoverOpen` and N08's `lyrics.online` both read back from `config.json`.
    - Fullscreen: N03 saw the peek as a card at the top edge, nested. A floating bar was not tried.
    - The lyrics column was checked against a stand-in shelld and once against the real `koompi-shelld`, and no request reached lrclib.net.
    - Every job's test runs nested in headless KWin, which is not the live desktop.

## The outages bug

**What happens.** `ShellServices` handles a service outage like this:
```
case "unavailable":
    root.outages[payload.service] = payload.reason;
    root.outages = root.outages;
```
The same in-place write plus self-assignment is used when a `state` clears an outage, and in `subscribe`/`unsubscribe` for `wanted`. On qt6-declarative 6.12.0-4, assigning a `var` property to itself does not notify other objects:
- a binding elsewhere that calls `ShellServices.outageOf(...)` is not re-evaluated;
- a `Connections { function onOutagesChanged() }` does not fire.

**The proof** is `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/varself/t3.qml`. I re-ran it while writing this report: `QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qml t3.qml`, with no display.
```
qml: before: {"status":"local"}
qml: self-assign outage: state {"status":"local"} stale false
qml: recovered: state {"status":"local","n":2} lyrics hits 1
qml: fresh-object outage: state null
```
- After the self-assignment, the binding still holds the old state and the `Connections` handler has not run.
- A fresh object (`Object.assign({}, …)`) does notify.

**What it breaks for lyrics** (the committed tree):
- During a shelld `lyrics` outage, `Lyrics.state` keeps the last state, so the column stays on screen with its index frozen.
- When the outage ends, `_stale` was never set, so the user's `online` choice is not sent again. shelld has reset `online` to false, so this fails closed: nothing is fetched without consent. But a user who ticked "Always look up" loses that until the next subscribe or daemon restart.
- A daemon restart is not affected. `onReadyChanged` still sets `_stale`, and the configure goes out (see the third FAIL below).

**The other reader.** `services/MediaClock.qml:16` reads `!ShellServices.outageOf("mpris")` in a binding in the same way. When shelld reports mpris unavailable, nothing re-evaluates that binding until the next `mpris` state, and none comes during an outage. So the fallback to the player's own position does not engage, and the page keeps extrapolating the last anchor. This is inferred from the code and the Qt proof; no test I ran covers it. The unapplied change fixes it too. I did not edit `MediaClock.qml` or `test_island_media.sh`, as you said.

**The three FAILs, all caused by the missing fix.** Evidence: the fail-without run, `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/run-nofix.log`. It was made with the lyrics lines only in `ShellServices.qml`, as committed. The acceptance run on the committed tree gives the same three lines.
```
FAIL an outage takes the column away: got 'disconnected lines beside', wanted 'disconnected -'
FAIL the first state after it sends the user's choice again: got '1', wanted '2'
FAIL and told the user's choice again: got '2', wanted '3'
```
- **First.** `outageOf("lyrics")`, called directly, sees the outage (`disconnected`). The `face` binding never re-evaluated.
- **Second.** No configure after the outage ended.
- **Third.** A knock-on of the second. After the daemon restart the configure did go out (the count went from 1 to 2), so the count is one short. The two checks between them pass: "and the column is back" and "after a daemon restart lyrics is subscribed again".

**How the fix was lost.**
1. 07:24: I made the fix in the working tree with the Edit tool.
2. I split the file into a lyrics-only half and an outages half: `scratchpad/ShellServices.{head,lyricsonly,outages,both}.qml`. `cmp` showed that `both` rebuilt the working file exactly.
3. I put `lyricsonly` in place and ran the test: `run-nofix.log`, exit 1, the three FAILs.
4. Restoring the fixed version (`cp …/ShellServices.both.qml dots/.config/quickshell/koompi/services/ShellServices.qml`) was **denied by the auto-mode classifier** ("Destructive or Unwanted Actions").
5. The next command, already queued, ran the test again on the tree without the fix. That is `run-fix.log`, which is misnamed: it has the same three FAILs.
6. I stopped and reported it. You ruled that neither of us re-applies it by any route. I committed `ShellServices.qml` as HEAD plus the lyrics lines.

**The patch**, for reading: `/home/userx/.tmp/N08-handoff/shellservices-outages.patch`, against the committed file. Every `outages` write, and the two `wanted` self-assignments, become fresh objects, through a small `without(map, key)` helper and `Object.assign`. It has one comment line. `git apply --check` (which changes nothing) says it applies cleanly to `74d3e55b3`.

**What I did not run.** Every run of `test_island_lyrics.sh` I made had `ShellServices.qml` without the fix. So:
- I have never seen the reconnect checks pass.
- I have not re-run `test_island_media.sh` or `test_shell_services.sh` with the fix.

The proof I owed you (that the reconnect case fails without the fix and passes with it) is half made: the "fails without" half only.

**What else that hides.** The test stops at its first FAIL. Its last two checks therefore never ran, on the committed tree or in any run I made:
- the shell log has no `TypeError`, `ReferenceError`, `Binding loop` or `Cannot assign` line;
- the test's curl shim log (`net.log`) is empty.

I checked the first of those another way: the shell logs of all six screenshot runs decode with no such line (see "Real run"). I did not check the second another way for the test's own run.

## Acceptance

All runs had `HYPRLAND_INSTANCE_SIGNATURE` unset. They ran on the committed tree (`74d3e55b3`), one at a time, each through `.work/tools/heavy.sh`:
`heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 bash tests/<t>.sh`.
- Script: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/accept.sh`.
- Logs: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/accept/<test>.log`.

```
test_island_lyrics exit 1           (the three reconnect FAILs above; missing fix)
test_island_media exit 0
test_island_shell exit 0
test_shell_services exit 1          (audiod does not build; baseline)
test_file_length exit 0
test_motion exit 0
test_private_bus exit 0
test_nested_hyprland_quiet exit 0
test_translation_keys exit 1        (my 16 new strings; expected)
```

**Tails**

- `test_island_lyrics.sh`: 36 PASS, 3 FAIL.
  ```
  ok   static: a Lyrics service and parts, ShellServices keeps lyrics, lrclib only in user-facing strings, no card
  PASS at rest nothing has subscribed to shelld's lyrics
  PASS the page open, lyrics is subscribed
  PASS and told online is off
  PASS no lyrics for the track: no column, no toggle
  PASS a local synced state puts the column beside the player
  PASS and the page is wider (416 to 640)
  PASS the lit line is lines[index]
  PASS the source line names the file
  PASS index + 1 lights the next line
  PASS and the list slides to it
  PASS with Reduce Motion the list swaps
  PASS a click on a line seeks the player to it
  PASS plain lyrics: nothing lit, Not timed, saved on this computer
  PASS the toggle shows and is on
  PASS L hides the column for the session
  PASS L again brings it back
  PASS the page on another player than shelld's: no column, no toggle
  PASS back on alpha the column returns
  PASS needs_consent: one compact row under the player, the page keeps its width
  PASS it says so, offers the lookup and names what is sent
  PASS nothing was looked up, and online is still off
  PASS Look up online sends exactly one lookup
  PASS searching: the button is off and an indicator shows
  PASS Always look up writes island.lyrics.online true
  PASS and sends configure online true
  PASS and the box is ticked
  PASS not_found: No lyrics found and nothing to press
  PASS offline: Could not reach lrclib.net and Try again
  PASS neither repeats the request by itself
  PASS Try again sends one lookup
  FAIL an outage takes the column away: got 'disconnected lines beside', wanted 'disconnected -'
  FAIL the first state after it sends the user's choice again: got '1', wanted '2'
  PASS and the column is back
  PASS after a daemon restart lyrics is subscribed again
  FAIL and told the user's choice again: got '2', wanted '3'
  PASS and the column is back
  PASS closing the page unsubscribes lyrics
  PASS island.lyrics.enable off: no subscribe on open
  PASS and no column and no toggle
  FAIL: the lyrics did not behave as the design says
  ```
  The warnings printed with it are the harness's usual ones: pipewire, the portal, missing state files, textinput. None names a lyrics file.
  - The brief's test list is covered: closed means no subscribe; local synced means the column, a wider page and `lines[index]`, with `index + 1` moving it; another player means no column; `needs_consent` gives `configure false`, no lookup, and one lookup per press; Always look up gives the config write and `configure true`; enable off means no subscribe and no column; close means `unsubscribe`.
  - It also checks the reconnect case (`configure` after an outage and after a restart), which the brief's corrections asked for. That is the part that fails here.
- `test_island_media.sh`: unchanged, 38 PASS, 0 FAIL.
  ```
  PASS Open Alpha closes the island
  ok   island media: Now Playing on toggle, the anchor's position and the player's without it, Space N P and a seek on the bus, one peek per new track at rest, the switcher, module nowPlaying, Open Alpha through koompi-launch, nothing fetched
  ```
- `test_island_shell.sh`: 20 PASS.
  ```
  PASS and reads back on the next start
  ok   island: not built at rest, peek without input, open with the keyboard, hover without it, off with enable, hoverOpen persists
  ```
- `test_shell_services.sh`: fails for the audiod reason only. Every check before it passes.
  ```
  ok   structure: members, no cross-crate deps, no subprocesses
  ok   no toolkit, windowing, drawing or http dependency in the tree
       347 passed, 0 failed, 21 ignored
  ok   workspace builds, tests and lints clean
  koompi-shelld conformance passed
  --- zig build
  build.zig:11:7: error: no field named 'ReleaseSafe' in enum 'lang.Optimize'
  FAIL: audiod does not build
  ```
- `test_file_length.sh`: `ok: 1093 files under cap, 29 allow-listed and not grown`.
- `test_motion.sh`: `ok   probe: every role inside the budget, Reduce Motion collapses spatial roles, the ladder and the waffle with them, the thinking dots hold still, the real drawer and search pill settle inside it, quickshell started the probe once`.
- `test_private_bus.sh`: four `ok` lines (private bus config, kwin isolation, no `/run/user`, the bus activates nothing).
- `test_nested_hyprland_quiet.sh`: `ok   static: every nested Hyprland in tests/ has update news off`.
- `test_translation_keys.sh`: `FAIL: 16 Translation.tr literal(s) have no key in en_US.json`. All 16 are mine; they are listed under "New Translation.tr strings".

**The acceptance grep**
```
$ grep -rn 'lrclib' dots/.config/quickshell/koompi
.../island/pages/media/LyricsColumn.qml:47:  ... Translation.tr("From lrclib.net")
.../island/pages/media/LyricsAsk.qml:36:     ... Translation.tr("Could not reach lrclib.net") ...
.../island/pages/media/LyricsAsk.qml:74:     text: Translation.tr("Sends the title, artist, album and length to lrclib.net")
.../modules/settings/PrivacyConfig.qml:111:  text: Translation.tr("Sends the title, artist, album and length of the song to lrclib.net")
```
Every hit is a user-facing string. There is no URL, and nothing in the QML makes a request. The test checks this statically too (`lrclib only in user-facing strings`).

## Fail-first

The new test ran on the wave-3 tree, `c099ea319`:
1. `git archive c099ea319 tests dots/.config/quickshell/koompi`, unpacked to `scratchpad/wave3/`.
2. `tests/test_island_lyrics.sh` copied in, plus the shapes files (not committed anywhere).
3. Run from there through `heavy.sh`.

Log: `scratchpad/failfirst.log`, exit 1.
```
FAIL: there is no Lyrics service (services/Lyrics.qml)
```
It stops at its first static check, so its dynamic half did not run on the old tree. On that tree the probe could not load either, because `Lyrics` does not exist.

## Full suite

**The run**
- Command: `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh`, from the worktree, on `74d3e55b3`. That is the committed tree, without the outages fix.
- Log: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/n08-suite.log`, `suite rc=1`.

```
233 passed, 2 skipped, 4 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_island_lyrics.sh test_shell_services.sh test_translation_keys.sh
```

**Against the baseline** in `.work/BACKLOG.md` (229 passed, 2 skipped, 3 failed: `test_audiod_no_socket`, `test_shell_services`, the `test_overview_tiling` flake):
- `test_audiod_no_socket` and `test_shell_services` fail for the baseline reason, `build.zig:11:7: error: no field named 'ReleaseSafe'` and then `FAIL: audiod does not build`. In `test_shell_services` everything before that passes: cargo test 347 passed, 0 failed, and `koompi-shelld conformance passed`.
- `test_translation_keys` fails, as expected: `FAIL: 16 Translation.tr literal(s) have no key in en_US.json`, and all 16 are mine.
- **`test_island_lyrics` fails, and that failure is not in the baseline.** It has 36 PASS and the same three reconnect FAILs, caused by the missing outages fix. So the brief's acceptance line "no failure that is not in the baseline" is **not met** on this tree. It can only be met with the fix, and the run that would show that was never made.
- `test_overview_tiling` passed this time.
- The suite counted 239 tests, against the baseline's 234 (`6e2a427cd` has 234 `tests/test_*.sh`).
  - Between `6e2a427cd` and `4bb2c65e7`, N01 to N07 added five (`test_island_{ask,day,media,peek,shell}.sh`) and deleted one (`test_media_empty_state.sh`), which gives 238.
  - My branch adds `test_island_lyrics.sh`, which gives 239.

## Real run (the real `koompi-shelld`)

**Build**
- `heavy.sh cargo build --release --locked -p koompi-shelld --manifest-path <worktree>/shell-services/Cargo.toml`, finished in 1m 13s.
- Log: `scratchpad/cargo.log`. It has no download or index-update line, and `Cargo.lock` is unchanged.

**The runs**
- Scripts: `/home/userx/.tmp/N08-handoff/shoot-real.sh dark|light` (1920x1200) and `shoot-size.sh 1366x768|680x900`.
- Each runs `.work/tools/hyprshot.sh` with `HYPRSHOT_SHELLD=<worktree>/shell-services/target/release/koompi-shelld`, so the nested session runs the real daemon on its private bus with its own HOME and `XDG_CACHE_HOME`.
- **The player.** The fixture player is `fixture/player.py`, copied from `test_island_media.sh` and run with the system `python3 -I` and `gi`, as identity `mpv`. Its tracks (`fixture/mpv.json`):
  1. "Morning Road", with a `file://` url and `morning-road.lrc` beside it;
  2. "ផ្លូវពេលព្រឹក", with a `file://` url and `phlov-pel-proek.lrc` beside it;
  3. "Untitled Demo", with no url, so shelld says `needs_consent`;
  4. "Field Recording 3", with no artist, so shelld says `not_found` without asking.
- The `.lrc` files are my own words. The `.flac` files are empty.

**The lit line follows the music**, read off the shots:
- `lyrics-*` at 0:06 lights `[00:05.50]` "I count the windows waking down the street";
- `lyrics-later-*`, ten seconds on at 0:16, lights `[00:15.50]` "A bicycle, a radio, a door";
- the Khmer track, seeked to 0:14 and shot at 0:17, lights its `[00:15.50]` line.

All three footers say "From a file beside the song". That is `source: sidecar` and `status: local`, from the real daemon reading the `.lrc`. `consent-*` and `not-found-*` are the real daemon's `needs_consent` and `not_found`.

**How I know nothing was fetched**

These hold for all four real runs (dark, light, 1366x768, 680x900):
1. `island.lyrics.online` was false in the fixture config and still false at the end. The run log's dump: `{"enable":true,"hoverOpen":true,"lyrics":{"enable":true,"online":false},"widgets":["weather","week"]}`.
2. No run pressed Look up online, and no step sends `lookup`. With `online` false and no `lookup`, the protocol says the daemon does not fetch.
3. `fixture/bin/curl` was first on `PATH`. It logs to `fixture/net.log` and exits 1. `KOOMPI_LYRICS_FETCH` pointed at `fixture/fetch-stub`, which logs to `fixture/fetch.log` and exits 1. **Neither log file exists.**
4. `test_shell_services.sh` reports no http dependency in shelld's crate tree, so a fetch would have to go through that fetch program.
5. At the end of each run, `ls -la $HOME/.cache/koompi/lyrics` in the nested HOME said `No such file or directory`, so nothing was cached from a fetch.
6. `readlink -f $KOOMPI_SHELLD` printed the worktree's release binary, so the daemon was the real one, not hyprshot's stub.

The host's network was not cut off: there was no network namespace. The proof is these logs, not a cut cable.

**Shell logs.** I decoded the six shot runs' `qs.qslog` files with `qs log <file>`. That reads a file only: display variables were unset and `XDG_RUNTIME_DIR` pointed at a scratch dir. None has a `TypeError`, `ReferenceError`, `Binding loop`, `Cannot assign`, `Lyrics` or `media/` line. The decoded logs are `scratchpad/qslog-raw-*.txt`.

## Screenshots

All are in `/home/userx/.tmp/N08-handoff/shots/`. I looked at each, in dark and in light. Raw runs, with `run.log`, `qs.qslog` and the Hyprland logs, are in `raw-real-{dark,light}/`, `raw-shim-{dark,light}/`, `raw-1366x768/` and `raw-680x900/`.

**How they were taken**
- `consent`, `lyrics`, `lyrics-khmer`, `lyrics-later`, `not-found` and `privacy`: the real run above, at 1920x1200.
- `searching` and `offline`: `shoot-shim.sh`, with a stand-in shelld (`fixture/shotshim.py`) that replays the state a step writes (`fixture/states/*.json`).
  - I did not make the real daemon reach those states, because that needs a `lookup` (a consent), and the rules say no run consents to a fetch.
  - The stand-in's command log has no `lookup`: subscribe, `configure {"online": false}`, unsubscribe.
- **Light**: `seed/colors-light.json` (N06's method) is copied into the nested HOME, and `printf '\n' | tee -a` on a scratch copy's `shell.qml` makes it reload.
  - The scratch copy is `lighttree/`. `diff -rq` against the committed tree differs only in that `shell.qml`.
  - The real light run (07:35) came before `a596eaaef`. That commit changes only the `searching` state, which no real-run shot shows. The shim light run (07:40) had it.
- **Which tree.** Every shot ran with `ShellServices.qml` as committed, without the outages fix. No shot shows an outage.
- **The desktop behind.** In light the desktop behind stays dark, because the nested session has no wallpaper, as in N04 and N06.

**What each shows**
- `lyrics-dark.png`, `lyrics-light.png`: the page with the column beside the player.
  - Left: the art plate, "Morning Road", "Sokha Lim", "Small Hours", `0:06` and `−3:13` at the seek bar's ends, and the transport.
  - Right: the line before, "The kettle hums before the light comes in", dim, wrapped to two lines.
  - The lit line, "I count the windows waking down the street", in the title face, larger, wrapped to two lines.
  - The next line, "And every step I take is somewhere new, a little furth…", dim, two lines, then the ellipsis.
  - Then "From a file beside the song".
  - The toggle (filled icon on a disc) sits at the right end of the title row. The page dots are under the transport.
- `lyrics-later-dark.png`, `lyrics-later-light.png`: at `0:16`, "A bicycle, a radio, a door" is lit. The long line is above it, dim and elided, and "The city stretches like it never slept" is below.
- `lyrics-khmer-dark.png`, `lyrics-khmer-light.png`: "ផ្លូវពេលព្រឹក" by "លឹម សុខា" at `0:17`.
  - The lit line is the long Khmer line. It wraps to two lines ("ពេលល្ងាចមកដល់ / ផ្កាយភ្លឺពេញមេឃ ហើយបទច…") and elides.
  - The subscript consonants (ល្ងា, ផ្កា, ម្ដា) and the vowels above and below the line draw whole. Nothing is clipped at the column's top or bottom, or between lines.
  - The title, artist and album in the left column shape correctly too.
- `consent-dark.png`, `consent-light.png`: "Untitled Demo".
  - Under the transport: the lyrics icon and "No lyrics on this computer".
  - Below that, the primary pill "Look up online" beside an empty "Always look up" box.
  - Then "Sends the title, artist, album and length to lrclib.net" in subtext.
  - The page keeps its 26 em width.
- `searching-dark.png`, `searching-light.png`: the same row with three thinking dots at its right end.
  - "Look up online" is a dim, plain pill. It is readable in both themes since `a596eaaef`. Before that, the light shot showed the label nearly invisible: a disabled primary pill loses its fill but keeps the on-primary text colour.
  - The box and the sends-line stay.
- `not-found-dark.png`, `not-found-light.png`: "Field Recording 3" (album "Tapes", no artist), then only "No lyrics found". Nothing to press.
- `offline-dark.png`, `offline-light.png`: "Could not reach lrclib.net" and a "Try again" pill. No box, no sends-line.
- `privacy-dark.png`, `privacy-light.png`: Settings, Privacy, Content policies.
  - "AI features" with its line.
  - Then "Look up song lyrics online", with the lyrics icon and its switch off, and under it "Sends the title, artist, album and length of the song to lrclib.net". It is built the same way as the row above.
- `lyrics-1366x768.png`: at 1366x768 the cap is about 1300 px, so **the column sits beside, not stacked**, and everything fits under the bar.
- `lyrics-680x900.png`: added to show stacking.
  - At 680 px the column is under the player, at the page's 26 em width. The lit line fits on one line, and the next wraps to two and elides.
  - There is an empty band between the transport and the first line. The synced list keeps a three-line height and centres the lit line in it.
  - The bar's media chip is hidden at this width (the bar's own behaviour).
- **Island opening.** Every `island page media` call showed the page. No first open looked dropped.

## Deviations, with reasons

1. **The outages fix is not committed, so three of my own checks fail on my branch.** You approved the fix. Applying it was then refused, and you ruled that it stays unapplied. Per your instruction, I kept the checks rather than drop or weaken them. They are the reconnect case the brief asked the test to prove, and they can only pass with the fix.
2. **1366x768 is beside, not stacked.** The brief expected a stack at 1366. The page widens to 40 em (640 px) whenever the cap allows it, and at 1366 the cap is about 1300 px. The column is stacked only below a 40 em cap, so I added a 680x900 shot to show the stacked layout.
3. **The 1366 and 680 shots use `hyprshot.sh`, not `shellshot.sh`.** `shellshot.sh` runs a fixed shelld stub and cannot run the real daemon, so it would show no column at all.
4. **`searching` and `offline` are from a stand-in shelld**, for the reason under "How they were taken".
5. **`a596eaaef`, the disabled pill.** `RippleButton` drops a disabled button's fill and `IslandPill`'s primary label is drawn for that fill, so I draw it as a plain pill while searching. I did not touch `IslandPill` or `RippleButton`.
6. **The toggle sits on the art and title row**, at its right end (`MediaTrack.qml`, the one change allowed there). Its icon is the Material Symbol `lyrics`, a speech bubble with a note, rather than `chat`. On it is a filled icon on a disc, off an outline: not told by colour alone.
7. **`hidden` lives on the `Lyrics` singleton**, so it holds for the session across page closes and opens, and a shell restart resets it. The config is not touched.
8. **The toggle and `L` also hide the ask row**, not only the lines: `shown()` is non-empty for both.
9. **`ThinkingIndicator` is reused** from `sidebarLeft/aiChat` for searching. It already holds still under Reduce Motion (`test_motion`).
10. **"♪" for an empty timed line.** shelld's parser keeps a timed tag with no words as a line with empty text (`shell-services/lyrics/src/lrc.rs`; the fixture has one at `[00:45.50]`). A note keeps the slot, so the list does not jump.
11. **The test's shelld is a shim**, as the brief asks. It replays scripted `lyrics` states, records commands, and can fake an outage and a daemon exit through flag files.
12. **The fixtures use the system `python3 -I` with `gi`**, as `test_island_media.sh` does. That is accepted.

## New Translation.tr strings

New, 16 (`test_translation_keys.sh` lists exactly these):
- "No lyrics on this computer", "Look up online", "Always look up";
- "Sends the title, artist, album and length to lrclib.net";
- "No lyrics found", "Could not reach lrclib.net", "Looking up lyrics";
- "From a file beside the song", "Saved on this computer", "From lrclib.net", "Not timed";
- "Lyrics", "Hide lyrics", "Show lyrics";
- "Look up song lyrics online", "Sends the title, artist, album and length of the song to lrclib.net".

Reused, with a key already: "Try again".

I did not edit the translation JSON; you add the keys at merge. With no keys, the Khmer UI shows these strings in English, so I could not check them in Khmer for clipping. Only the Khmer lyrics and track text were checked.

## Open questions and things left for the lead

- **The outages fix.** Applying `shellservices-outages.patch` is the user's and your decision. Once it is in, these need running, and none of them was run with it:
  - `test_island_lyrics.sh`, which should pass all 39 checks and then reach its error-log and `net.log` checks;
  - `test_island_media.sh` and `test_shell_services.sh`, to show nothing else moved;
  - ideally a check of MediaClock's `outageOf("mpris")` fallback, which no test covers today.
- **Two players.** shelld follows its own active player. With two players, picking the other in the switcher shows no column and no toggle; the test checks this as "the page on another player than shelld's". I did not pin or add a protocol command.
- **A possible brief `needs_consent` flash.** With `island.lyrics.online` already true, the first state after subscribe can arrive before the daemon has applied the `configure {online: true}` sent with the subscribe. For one state the row could offer Look up online. I did not see it in any run, and I did not try to suppress it.
- **`L` means two things.** On Now Playing, `L` hides lyrics. On Timer it takes a lap. Keys are per page, so they do not collide, but the cheatsheet may want both.
- **`docs/navigation.md` line 72** still says "built so far: Now Playing, Day and Timer". That was stale before N08 (Ask and Translate landed with N07). It is outside the one sentence I was given, so I left it.
- **The design doc's section 11** says the lyrics column was checked against a stand-in and the real daemon. It says nothing about the reconnect checks failing for want of the outages fix. If the fix does not land, that may deserve a line.
- **The stacked layout at narrow widths** leaves an empty band above the lines (see `lyrics-680x900.png`). A shorter list when stacked would close it. I left it, because the stack only shows below a 40 em cap.
- **No live-host check.** Nothing was deployed. A repository pass, and a nested real-daemon run, are not proof that the live desktop works.
