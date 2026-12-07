# Job E report: Automatic, ChatGPT when online, this computer otherwise

Worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-af1abdf55971f43f2`, branch `worktree-agent-af1abdf55971f43f2`, base `275eab173`.
Nothing was pushed, merged or deployed. No sign-in, no request to OpenAI or to any model endpoint, no read of the real credentials file or the keyring, no touch of the live session.

## Commits

```
cecd1a7ec tests: Automatic's nested KWin states its private bus, home and runtime dir on its own line
999825012 docs: Automatic, its inputs, the fallback and the hold
76521ca1e tests: Automatic's routes, fallbacks, thread and fade, with nothing leaving loopback
2ce902b6a settings: one switch, use ChatGPT when online, beside the plan model
075f30c32 chat: Automatic is the picker's first row, and the status line fades between routes
8519b43f4 ai: Automatic sends to the ChatGPT plan when online, this computer otherwise
```

## Diff

`git diff --stat 275eab173..HEAD | tail -1`:

```
 12 files changed, 1439 insertions(+), 23 deletions(-)
```

`git diff --name-only 275eab173..HEAD`:

```
docs/agents/ai.md
dots/.config/quickshell/koompi/modules/koompi/aiChat/composer/ChatStatusBar.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/composer/ModelPicker.qml
dots/.config/quickshell/koompi/modules/settings/ai/ChatGptProvider.qml
dots/.config/quickshell/koompi/services/Ai.qml
dots/.config/quickshell/koompi/services/ai/AutoRoute.qml
dots/.config/quickshell/koompi/services/ai/ModelRegistry.qml
dots/.config/quickshell/koompi/services/ai/Requester.qml
dots/.config/quickshell/koompi/services/ai/request-errors.js
tests/test_ai_auto_route.sh
tests/test_ai_model_picker.sh
tests/test_settings_knobs_read.sh
```

None of the founder's nine files is in that list: `docs/manual/03-desks.md`, `docs/navigation.md`, `hypr/hyprland/lib/init.lua`, `hypr/hyprland/variables.lua`, `bar/WindowActionsMenu.qml`, `bar/Workspaces.qml`, `settings/BarConfig.qml`, `waffle/taskView/TaskViewContent.qml`, `tests/test_desk_walk_bounded.sh`. Nothing under `modules/koompi/island/**` and no `translations/*.json` either.

Every file is one the job owns. `test_settings_knobs_read.sh` changed only for the one ALLOWED row, now `declare -a ALLOWED=()` again.

## Changes, by file and line (HEAD)

Paths are under `dots/.config/quickshell/koompi/`.

### `services/ai/AutoRoute.qml` (new, 172 lines)

All the logic. `engine` is the Ai facade.

- `:15` `active`: `Persistent.states.ai.model === "auto"`.
- `:17` `online`: `Network.linked && !Network.captivePortal`, not `Network.connected` (a plain-HTTP fetch, "limited" wherever port 80 is blocked).
- `:18` `signedIn`: `ChatGptAccount.signedIn && ChatGptAccount.planUsage`.
- `:21-27` `planId`: `Config.options.ai.planModel` if the registry holds it as an `auth: "chatgpt"` entry. With no `planModel`, the first plan entry, so a config from before D's list keeps working.
- `:28` `available`: a plan model resolves. Nothing is offered otherwise.
- `:30-34` the hold: `holdUntil` and a one-shot `holdTimer`, in memory only.
- `:36-41` `nextReason`, first match wins: "no model picked", "offline", "signed out", "plan limit", else "none". `nextId` is `planId` for "none", else `localId` ("local").
- `:44-48` the turn: `turnId`, `turnReason`, `requests`, `fallback`, `fallbackSeconds`.
- `:50-53` outputs: `effectiveId` and `reason` (the turn's while one is held, else the next), `onPlan`, `label`.
- `:55-61` `entry`: Automatic's row for the picker and `/model`. Its `description` is `describe(nextReason)`.
- `:63-83` `reasonText` and `describe`: "Using ChatGPT plan", or "On this computer · <reason>".
- `:85-95` `pick`: what `setModel("auto")` does. It stores "auto" only when a plan model is picked; otherwise it says "No plan model picked" and stores nothing.
- `:97-102` `decide`, `:104` `take` (at send), `:109-114` `begin` (each request; a request with no turn held, such as a retry after the turn ended, takes a route then).
- `:117-126` `claims(message)`: true only for the turn's first plan request, when the message's text is exactly the error `request-errors.js` just rendered, and that error is a fallback kind.
- `:129-143` `settle`: called from `onExited`. A claimed turn falls back; an aborted claimed turn saves and finishes; a turn with no tool round left is released.
- `:145-157` `fallBack`: removes the failed answer, keeps an attachment path, sets the hold for a limit, routes the turn to `local` with reason "plan limit" or "unreachable", and adds the one interface line.
- `:160-165` `hold`: the reset the error named, else fifteen minutes. `:167-171` `release`.

### `services/ai/ModelRegistry.qml` (398 of 403)

- `:100` `currentModelId` answers `autoRoute.effectiveId` when "auto" is stored. `getModel()` and `currentApiStrategy` follow from it, so a request never looks up "auto".
- `:114-119` the old-id migration skips "auto". The two-line comment became one and the nested `if` one condition, so the file shrank by one line.
- `:274` `setModel("auto")` goes through `autoRoute.pick`. Any other pick stores that pick, as before.

### `services/ai/Requester.qml` (397)

Four hooks, one line each:

- `:84` `markDone`: if `claims(message)`, return before the post-response hook, the error streak and the save.
- `:135` `makeRequest`: `begin()`.
- `:269` `onExited`: if `settle(...)`, call `makeRequest()` again.
- `:363` `sendUserMessage`: `take()`.

### `services/Ai.qml` (392)

- `:26` one line in the header list.
- `:42` `readonly property AutoRoute autoRoute`.
- `:56-57` `models` and `modelList` put `auto` first while `autoRoute.available`. Otherwise they are the registry's own objects, so an existing user gets the same values as at base.

### `services/ai/request-errors.js` (180)

- `:148-150` `explain` records `lastFailure`: the explained error, `fallbackKind(e)` and `resetSeconds(e)`.
- `:156-158` `render` writes the rendered text into that record.
- `:162-171` `fallbackKind`:
  - `chatgpt_auth_5` gives "unreachable". Any other `chatgpt_auth_*` gives "".
  - `usage_limit*` or `usage_not_included` gives "limit". On a plan entry, `*quota*`, a 429 or `rate_limit_exceeded` also gives "limit".
  - A plan entry with status -1 or code `unreachable` (curl's `000`) gives "unreachable".
- `:174-180` `lastFailure` and `takeFailure()`. The file is `.pragma library`, so AutoRoute and the strategies share the record.

### `modules/koompi/aiChat/composer/ModelPicker.qml` (332)

- `:22` `autoPicked` (Persistent says "auto") and `:23` `checkedId`. The mark goes on Automatic's row while `currentId` is the model it answers with. With no Automatic row, it falls back to `currentId`.
- `:118`, `:225`: the opening highlight and the mark use `checkedId`. The subtitle already showed `description`, so Automatic's two lines need no new code. The picker still does not know `Ai`.

### `modules/koompi/aiChat/composer/ChatStatusBar.qml` (352)

- `:35-40` `routeLabel` (Automatic's label; else "Using ChatGPT plan" for a plan entry, as at base), `routeKey` (icon, name, label), `shownKey`/`shown` (what is drawn) and `routeOpacity`.
- `:69-77` on a route change under Automatic, `routeSwap` restarts. Otherwise, and on the first value, the text swaps at once, as at base.
- `:80-101` `routeSwap`: two halves of `Appearance.animation.elementMoveFast` (`duration / 2` each, its own easing). The text swaps at the dip.
- `:195`, `:204`, `:230-236`: the icon, the model name and the label read `shown` and share one `routeOpacity`. They have objectNames for the test. The label shows whenever it has text.

### `modules/settings/ai/ChatGptProvider.qml` (353)

- `:46` `automatic`.
- `:56` `pick()` refuses "auto" as a plan model id. `:60-65` the first plan model picked stores "auto". A later pick leaves the switch as it is.
- `:280-311` `autoRow` (objectName `autoSwitch`), "Use ChatGPT when online", a `ConfigSwitch`-shaped row. On stores "auto", off stores "local". It is shown once a plan model is picked.
- `:312-320` `autoNote`: "Questions, and the memory sent with them, go to OpenAI when you're online."

### `docs/agents/ai.md`

- One bullet under the plan's models, for the switch.
- A new section, "Automatic", covering: when it is offered, the route and its reasons in order, what is shown, how the route is taken at send, the fallback (once, which failures), the hold, how a fallback is seen in code, the thread, and the test.

### Tests

- `tests/test_ai_auto_route.sh` (new, 1046 lines): see "Fail before, pass after".
- `tests/test_ai_model_picker.sh`:
  - Static: `Ai.modelList` lists Automatic first only with a plan model; the row describes where the next message goes; `autoPicked` exists.
  - Probe: a third fake picker fed AiChat's rows. It checks that Automatic is first and marked while `currentId` is `gpt-x`, that the highlight opens on it, both subtitles (through `Accessible.description`), that a hand pick reports its id, that the mark moves to `currentId` once a hand pick is stored, and that with no Automatic row the mark is on the model it answers with.
- `tests/test_settings_knobs_read.sh`: the `ai.planModel` row is removed. AutoRoute reads it.
- `cecd1a7ec`: the first full suite failed `test_private_bus.sh` and `test_qs_isolation.sh` on `test_ai_auto_route.sh:325`.
  - The cause: those lints read the `kwin_wayland` line itself, and it took its bus config from a variable and its HOME, runtime dir and display isolation from the outer `env -i`.
  - The fix: the line now says `env -u WAYLAND_DISPLAY -u DISPLAY HOME="$AUTO_RUN/home" XDG_RUNTIME_DIR="$AUTO_RUN/rt"` and `--config-file="$REPO_ROOT/tests/private-bus.conf"`. These are the same values as before, so behaviour is unchanged.
  - Both lints pass now, and the test passes again (`run3.out`). The screenshots were taken with the fixture before this commit.

## Fail before, pass after

`tests/test_ai_auto_route.sh` is the new test. Every request it makes goes into a `unshare -rn` namespace where `lo` is the only interface. A curl shim allows only `127.0.0.1:18080` and `127.1:18080`, and a proxy canary on 18081 must stay unused. The sign-in is the `KOOMPI_CHATGPT_AUTH` stand-in, with the real `chatgpt_auth.py` reading temporary credentials. The test asserts all of this at the end.

**Before.** The test run on a checkout of base `275eab173` (`/home/userx/.tmp/E-handoff/base-run.out`):

```
FAIL: missing services/ai/AutoRoute.qml: there is no Automatic route
exit=1
```

**Two mutants** show the probe catches more than a missing file:

- `claims()` always returns false, so nothing ever falls back (`mutant-run.out`):
  ```
  FAIL timed out waiting for the local answer to token5
  PROBE FAILED 1
  exit=1
  ```
- `routeSwap` cut to an instant swap, so there is no fade (`mutant-fade.out`). It fails 12 checks:
  ```
  FAIL fade: the fade starts within the first two frames  got=false want=true
  FAIL fade: frames in between, not a cut  got=false want=true
  FAIL fade: it dips to nearly nothing  got=false want=true
  ...
  FAIL reduce motion: back to full within 100 ms and two frames  got=false want=true
  FAIL reduce motion: spread over at least half of it  got=false want=true
  PROBE FAILED 12
  exit=1
  ```

**After**, 79 PASS, both probes `PROBE OK`, `exit=0`: `run2.out` on `999825012`, and `run3.out` on HEAD `cecd1a7ec` after the isolation fix. The last lines:

```
ok   requests: 17 recorded, each phase sent what its route should, every host 127.0.0.1 or 127.1, nothing through the proxy canary, loopback the only interface
ok   automatic: the table of inputs, the registry on the effective model, decided at send, unreachable and the limit answered here once, the hold, 3 and 4 and a hand pick never rerouted, a thread across routes with valid history, the picker rows, the status line fades; an existing user sees no change; every request went to 127.0.0.1
exit=0
```

**How the acceptance list maps to the test**

- Linked or a captive portal; wifi connected, limited or offline; signed out; no plan usage; no plan model: one `route` check per input. Each check covers `effectiveId`, `currentModelId`, the model, the strategy, `reason`, the picker row, the status line and Ask's label.
- "The link drops while an answer streams": `decided:`. The answer finishes on the plan, and the picker already says where the next message goes.
- Unreachable, two ways: `token5` (the helper exits 5 at token refresh) and `drop` (curl `000`). Each gives one user message, one fallback line and one local answer.
  - Requests per phase are (plan, local, issuer): token5 `(0, 1, 1)` and drop `(1, 1, 0)`. So the plan was tried once.
  - Neither sets a hold, and the next message tries the plan again.
- Limit: the same, then `held` sends `(0, 1, 0)`: answered here without trying the plan, and no new line. Then `after-hold` returns to the plan. With no reset named, the hold is fifteen minutes.
- Cases that never reroute:
  - `auth4` shows the sign-in message.
  - `auth3` says there is no plan usage.
  - `manual`: a hand-picked plan model that fails is not rerouted.
- Open in window: a static check. Ask's "Open in window" only calls `IntelligenceContext.openChat()` on the same `Ai` singleton, so the effective model carries over.
- The cross-route thread: `x1`, `x2` and `x3`. See below.
- An existing user: a second run, with no "auto" and no plan model.
  - Automatic is not offered.
  - `Ai.models` and `Ai.modelList` are the registry's own objects.
  - There is no route label on the status line.
  - The picker marks the stored model.
  - The network changes nothing.
  - `/model auto` is refused.
  - That run sends no POST.
- Other request checks:
  - No interface line ("Answered on this computer", "Model set to") goes into any model body.
  - Plan requests carry only the stand-in bearer, and local requests carry none.
- Caps: ModelRegistry is 398 of 403, Requester 397, Ai.qml 392.

`tests/test_ai_model_picker.sh` passes (`model-picker.out`): the seven Automatic checks listed above, plus all of the existing ones.

## Motion proofs

**1. Sampled per frame, in the test.** A `FrameAnimation` records `routeOpacity` and the drawn text on every frame while the network flips to offline (`run2.out`):

```
INFO fade: 33 frames sampled, 11 faded, lowest 0.000 at 69 ms, text swapped at 69 ms, back to 1 at 168 ms (wall clock 169 ms); duration 200 ms
INFO reduce motion: 29 frames sampled, 6 faded, lowest 0.000 at 16 ms, text swapped at 33 ms, back to 1 at 83 ms (wall clock 83 ms); duration 100 ms
```

Each run passes eight checks:

- the text changed
- icon, name and label share one opacity on every frame
- it starts within two frames
- frames in between, not a cut
- it dips to nearly nothing
- old text until the dip, new text after it
- back to full within the duration plus two frames
- spread over at least half of it

A hand pick swaps at once and never fades. Qt's animation clock jumps on an animation's first tick, so the first two samples share one timestamp.

**2. Captured frames, in a compositor.** I used `burst.py` in the scratchpad: back-to-back `org.kde.KWin.ScreenShot2.CaptureWorkspace` calls on the nested KWin, inside the same loopback-only namespace. There were 48 captures. The network flips to offline 30 ms after the first one. Files: `/home/userx/.tmp/E-handoff/burst/burst-00.png` to `burst-47.png`, `burst-times.txt`, and two labelled crops of the status pill, `montage-0.png` and `montage-1.png`.

- **Real spacing.** Captures returned 7.3 to 26.5 ms apart, about 10 ms typically. The picture changed every 9 to 25 ms, which is every compositor frame at 60 Hz. Two consecutive shots are therefore far under the 200 ms in the backlog, and the sequence shows the middle of the fade, not just its ends.
- **Start.** Frames 00 to 07 (+0 to +68 ms) show "gpt-auto-probe · Using ChatGPT plan" at full ink.
- **Middle.** I measured the ink of the icon and model name against the pill's background, normalised to the first frame. In capture order the distinct frames were:
  - frames 08, 09, 11, 12 and 14 (+77 to +147 ms): 0.61, 0.28, 0.13, 0.06, 0.04
  - frame 15 (+161 ms): 0.00, the pill empty apart from the dot and "0% full"
  - frames 16, 18, 19, 21 and 23 (+172 to +234 ms): 0.41, 0.75, 0.91, 0.97, 1.00 of the new state
  - The probe's own samples in the same run were 0.592, 0.253, 0.095, 0.028, 0.005, 0, then 0.408, 0.747, 0.905, 0.972, 0.995 and 1, so the captured pixels follow the sampled curve.
- **End.** From frame 23 (+234 ms) to frame 47 (+509 ms): "probe-local · On this computer · Offline" at full ink, unchanged.
- **Seen.**
  - The captured frames trail the QML value by about 35 ms, two frames, which is render and present time.
  - The pill's width changes at the dip (frame 15), while its text is invisible: it widens by about 3 px each side, so the dot and "0% full" shift by 3 px.
  - The composer's model chip fades too ("Auto Probe" dimmed in `burst-12.png`). That is the existing `animateChange: true` in `ApiInputBoxIndicator.qml:31`, not this job's code.
  - Ask's footer swaps at once, to "Probe (Local) · On this computer". Ask is B's.

I did not measure `hyprshot.sh`'s spacing. It runs the real shell outside any network namespace, and the assistant asks `127.0.0.1:9379` (this machine's model server) for local models. That would break "no request to any model endpoint", so every capture here comes from the namespaced KWin probe.

## Full suite

**The command.** On HEAD `cecd1a7ec`, through `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1`, with `scratchpad/run-no-e2e.sh`. That is `tests/run.sh` with `TESTS_DIR` pointed at this worktree and `test_ai_e2e.sh` left out; the reason is under "What I could not do". The log is `/home/userx/.tmp/E-handoff/suite.out`.

```
==> test_ai_e2e.sh excluded: it sends a chat completion to this machine's model server on 127.0.0.1:9379
...
238 passed, 2 skipped, 3 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_shell_services.sh test_translation_keys.sh
exit=1
```

**Against the baseline**

- `test_audiod_no_socket.sh` and `test_shell_services.sh` fail as at baseline: "FAIL: audiod does not build".
- `test_translation_keys.sh` fails only on this job's nine new strings, which is expected because the lead adds the keys:
  ```
  FAIL: 9 Translation.tr literal(s) have no key in en_US.json:
  "ChatGPT can't be reached"
  "Couldn't reach ChatGPT. Answered on this computer."
  "No plan model picked"
  "Not signed in to ChatGPT"
  "Offline"
  "Plan limit reached"
  "Questions, and the memory sent with them, go to OpenAI when you're online."
  "Use ChatGPT when online"
  "Your ChatGPT plan's limit is used up for now. Answered on this computer."
  ```
- The count: 244 test files at HEAD (243 at base, plus `test_ai_auto_route.sh`). With one left out, 243 ran: 238 + 2 + 3.
- `test_ai_auto_route.sh`, `test_ai_model_picker.sh` and `test_settings_knobs_read.sh` pass.

**Earlier runs, kept for the record**

- `suite-slept.out`: the machine slept, and run.sh stopped itself after 60 tests.
- `suite-before-lint-fix.out`, on `999825012`: 235 passed, 2 skipped, 6 failed.
  - Of the six, `test_private_bus` and `test_qs_isolation` were mine, fixed in `cecd1a7ec`.
  - `test_overview_tiling` was the known drag flake, and it passed in the final run.

## Screenshots, and what I saw in each

All are in `/home/userx/.tmp/E-handoff/shots/`.

**Setup**

- One probe window holds the real `AiChat` (the window's Chat pane), the real `AskView` (Ask's content) and the real `ChatGptProvider` card. It runs in KWin inside the loopback-only namespace, with the test's fixture.
- The plan models come from the stand-in: "Auto Probe" (`gpt-auto-probe`) and "Other Probe".
- The local model is "Probe (Local)" on `127.0.0.1:18080`.
- Dark is Appearance's default palette. Light is N04's seed (`fixtures/colors-light.json`) applied through `MaterialThemeLoader.applyColors`.
- The probe sets the shell's own pragmas, including `QT_QUICK_CONTROLS_STYLE=Basic`. Without it, a first run drew the transcript's TextAreas as white boxes, so those shots were discarded.
- `qs.log` matched none of the error patterns.
- All 11 requests went to `127.0.0.1:18080`, and `netns.txt` shows `lo` only.

**The shots**

- `dark-plan.png`
  - Status line: cloud icon, "gpt-auto-probe", "Using ChatGPT plan".
  - Transcript: the answer, headed "KOOMPI AI · remote · Auto Probe".
  - Ask: the answer, footer "Auto Probe · ChatGPT".
  - Settings: the plan card with Auto Probe picked, "Use ChatGPT when online" on, and the note "Questions, and the memory sent with them, go to OpenAI when you're online." below it.
  - The switch's label starts about 8 px right of the note and of "Pick the model…". That is the RippleButton's own padding, as in a ConfigSwitch row.
  - The composer chip names the effective model, "Auto Probe".
- `dark-plan-picker.png`: "Which model answers".
  - Row 1 is Automatic: checked, highlighted, subtitle "Using ChatGPT plan".
  - Then stealth/ox-alpha, Probe (Local), Auto Probe ("Using ChatGPT plan") and Add a provider.
  - No other row is checked.
- `dark-offline.png`
  - Status line: laptop icon, "probe-local", "On this computer · Offline".
  - Ask's footer: "Probe (Local) · On this computer".
  - Chip: "Probe (Local)".
- `dark-offline-picker.png`: Automatic is checked, subtitle "On this computer · Offline". The rest are unchanged.
- `dark-fallback.png` (plan request dropped, curl `000`)
  - Window, in order: the user message "How many people live there?", the line "Couldn't reach ChatGPT. Answered on this computer." (plain text, no bubble), then the answer headed "KOOMPI AI · local · Probe (Local)".
  - Ask: the line, then the answer under it.
  - Ask's footer reads "Auto Probe · ChatGPT", because back online the next message goes to the plan. It names the next route, not the one that answered.
- `dark-km.png` (Khmer, the same fallback)
  - Status line: "កំពុងប្រើគម្រោង ChatGPT".
  - The fallback line in Khmer in the window and in Ask.
  - Settings: the switch "ប្រើ ChatGPT ពេលមានអ៊ីនធឺណិត" and the note in Khmer.
  - No clipping. The Khmer subscripts fit the line height.
  - Strings outside this job stay English, because the placeholder file carries only this job's strings.
- `dark-km-picker.png` (Khmer, offline)
  - Automatic is "ស្វ័យប្រវត្តិ", subtitle "នៅលើកុំព្យូទ័រនេះ · គ្មានអ៊ីនធឺណិត". The row grows a few pixels for the Khmer glyphs, and nothing is cut.
  - The Auto Probe row says "កំពុងប្រើគម្រោង ChatGPT".
  - Ask's footer: "Probe (Local) · នៅលើកុំព្យូទ័រនេះ".
- `light-plan.png`
  - The light palette: a teal switch and radio, "Using ChatGPT plan" on the status line, Ask's footer "Auto Probe · ChatGPT".
  - The Khmer fallback line from the previous turn stays Khmer after switching back to English. An interface line is stored text, rendered once when it is added, like every interface message.
- `light-plan-picker.png`: Automatic checked, with a teal-tinted highlight and "Using ChatGPT plan".
- `light-limit.png` (`usage_limit_reached` with a reset)
  - Window: "Your ChatGPT plan's limit is used up for now. Answered on this computer.", then the local answer.
  - Status line: "On this computer · Plan limit reached".
  - Ask: the line and the answer, footer "Probe (Local) · On this computer". The hold makes this computer the next route.
- `light-limit-picker.png`: Automatic's subtitle is "On this computer · Plan limit reached".
- `light-km.png` / `light-km-picker.png`: the limit line, the status line and Automatic's subtitle in Khmer ("…អស់កម្រិតគម្រោងហើយ") on the light palette. No clipping.

**The Khmer text** comes from my placeholder `km_KH.json` (copy in `fixtures/`), loaded from the run's `$XDG_CONFIG_HOME/koompi/translations/`. The repository ships no `km_KH.json`; the Khmer is only there to check glyph height and width on these surfaces. The real translations are the lead's.

## The cross-route thread's request bodies

The full bodies are in `/home/userx/.tmp/E-handoff/thread-bodies.json`, with tools and instructions cut short. The raw log is `bodies/auto/requests.jsonl`.

The thread has three turns: the plan with a tool call, this computer, then the plan again.

1. `x1` plan, `POST 127.0.0.1:18080/v1/responses`, `Bearer at-auto…`, model `gpt-auto-probe`. Input: `message[user]`.
2. `x1` plan, the same endpoint. Input: `message[user]`, `function_call(call_auto_1)`, `function_call_output(call_auto_1)`.
3. `x2` local, `POST 127.0.0.1:18080/v1/chat/completions`, no Authorization, model `probe-local`. Messages:
   - `system`
   - `user`
   - `assistant` with `tool_calls[call_auto_1]`
   - `tool(call_auto_1)`
   - `assistant` "Plan read the settings."
   - `user` "x2: and now offline"
4. `x3` plan, `/v1/responses`. Input:
   - `message[user]`
   - `function_call(call_auto_1)`
   - `function_call_output(call_auto_1)`
   - `message[assistant]` "Plan read the settings."
   - `message[user]` "x2…"
   - `message[assistant]` "Local second turn."
   - `message[user]` "x3: back online"

The test checks that each body is valid for its format:

- Every tool call is answered by id before the next message.
- The plan's tool round trip and answer reach the local history.
- The local answer and the tool round trip reach the plan's history.

## Ask and the fallback line

Ask shows the fallback line as built, and no edit is needed: the line, then the answer under it, in `dark-fallback.png`, `dark-km.png`, `light-limit.png` and `light-km.png`.

One thing for B to decide: Ask's footer names the route the next message would take, not the one that answered. After an "unreachable" fallback, back online, it says "Auto Probe · ChatGPT" under an answer that came from this computer. After a limit fallback it says "On this computer", because of the hold. If B wants the footer to name the answering route, it would need to read the answer message's `model`. I have not written that edit, because it is a design choice, not a defect.

## Strings

`Translation.tr` strings added by this job:

| String | Key in `en_US.json` |
|---|---|
| "Automatic" | already exists |
| "Offline" | needs one |
| "Not signed in to ChatGPT" | needs one |
| "No plan model picked" | needs one |
| "Plan limit reached" | needs one |
| "ChatGPT can't be reached" | needs one |
| "Couldn't reach ChatGPT. Answered on this computer." | needs one |
| "Your ChatGPT plan's limit is used up for now. Answered on this computer." | needs one |
| "Use ChatGPT when online" | needs one |
| "Questions, and the memory sent with them, go to OpenAI when you're online." | needs one |

- Reused: "Using ChatGPT plan" (moved from a literal in ChatStatusBar into `routeLabel`, so it is still used), "On this computer" and "Model set to %1". All three already have keys.
- Orphaned: none. The one removed `Translation.tr` line was "Using ChatGPT plan", which is still used in three places.
- `test_translation_keys.sh` fails until the lead adds the nine keys. That is expected.

## OpenAI behaviour: confirmed or guess

| Behaviour | Status |
|---|---|
| `chatgpt_auth_5` means unreachable, so fall back | confirmed as our helper's code: `chatgpt_auth.py:54` `EXIT_NETWORK = 5`, raised for "could not reach" (`:145`) and also for a renewal the issuer answered with an error that is not a sign-in end (`:243`). Both fall back, and neither holds. |
| `chatgpt_auth_4` (`EXIT_SIGN_IN`: the sign-in ended or is missing, or a 401) and `chatgpt_auth_3` (`EXIT_SCOPE`: no plan usage) never fall back | confirmed: the same file, `:242`, `:252`, `:258`, `:297` |
| curl status `000` / no HTTP status on a plan request means unreachable | confirmed: curl's own behaviour |
| `usage_limit_reached`, with `resets_in_seconds` or `resets_at`, means the plan limit, held until the reset | guess: the codes and fields `request-errors.js` already parsed at base (`:47-48`, `:98`, `:116`). Never seen from OpenAI here. |
| `usage_not_included` means the limit | guess, on the same basis |
| On a plan entry, a 429, `rate_limit_exceeded` or `*quota*` means the limit | guess, on the same basis (base `:116`) |
| No reset named means a fifteen-minute hold | our choice, not OpenAI's |

## The paragraph for `docs/navigation.md`

To go after line 41, which ends with the `intelligence` IPC targets:

> Both sizes answer with one model. With Automatic picked (`ai.model` "auto", offered once a ChatGPT plan model is picked), a message goes to the plan model when the machine is linked with no captive portal and signed in with plan usage, and to the model on this computer otherwise; the route is fixed when the message is sent. The picker's first row and the status line say which, and why when it is this computer; Ask's footer names ChatGPT or "On this computer". A plan request that fails before any text, unreachable or out of plan usage, is answered once on this computer with one line saying so.

## An edit for a file I do not own

`services/ai/ExtraModels.qml:48` accepts an extra model with the id "auto". Such an entry would be shadowed by Automatic in `Ai.models`. The edit:

```qml
            if (id.length === 0 || endpoint.length === 0 || id === "remote" || id === "local" || id === "auto") {
                root.warnOnce(i, entry, `an entry needs a "model" id (not remote/local/auto) and an "endpoint"`);
```

## Existing users

There is no migration and nothing to migrate:

- "auto" is stored only by picking Automatic, or by the first plan-model pick in Settings, and both need a plan model.
- Without "auto", `Ai.models` and `Ai.modelList` are the registry's own objects and `currentModelId` is unchanged.
- The test's plain run shows no difference, and it sent no request.

## What I could not do, or did differently

- **The full suite ran without `tests/test_ai_e2e.sh`.** That test sends `GET /v1/models` to this machine's real LiteRT model server on `127.0.0.1:9379`, which is socket-activated and listening now. When the server answers, it also sends a real chat completion ("Write a 400 word essay about rivers.") to `/v1/chat/completions`. That breaks "never send any request to OpenAI or to any model endpoint". I ran a scratch copy of `tests/run.sh` (`scratchpad/run-no-e2e.sh`) that differs in two lines: `TESTS_DIR` points at this worktree, and that one test is skipped with a printed reason. The lead's runs include it.
- **Screenshots come from a probe window**, not the island and the Intelligence window in Hyprland. The probe holds the real `AiChat`, `AskView` and `ChatGptProvider`. `hyprshot.sh` runs the real shell outside a network namespace, where the assistant asks this machine's model server for its models.
- **The Khmer is my placeholder.** There is no `km_KH.json` in the repository.
- **`hyprshot.sh`'s shot spacing was not measured**, for the same reason. KWin's spacing is above.

## Decisions for the lead

1. Whether Automatic turns on at the first plan-model pick, or waits for the switch. The design (7.3) says it turns on, and section 12 leaves it open for the founder. Built as designed: `ChatGptProvider.qml:60-65`.
2. Whether to drop `test_ai_e2e.sh` from the workers' suite or keep it the lead's alone, given what it sends to the machine's model server.
3. Whether Ask's footer should name the answering route rather than the next one (B's file).
4. The ExtraModels edit above (not my file).
5. The nine `en_US.json` keys.
6. Optional: indent the switch's note to the switch label (`Layout.leftMargin: autoRow.leftPadding` on `autoNote`, `ChatGptProvider.qml:312`), or leave it level with "Pick the model…", as built.

## Temp paths

Each run's temp directory was removed by its own trap. Those directories were `/home/userx/.tmp/tmp.sDx5f3CDqa` (screenshots) and `/home/userx/.tmp/tmp.hrpSqXK7Mu` (the burst). The evidence is kept in `/home/userx/.tmp/E-handoff/`.
