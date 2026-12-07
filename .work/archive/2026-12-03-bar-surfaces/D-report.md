# Job D: a ChatGPT sign-in ends with a model

Worker: Opus, worktree `.claude/worktrees/agent-a43246797dc267fb6`, branch `worktree-agent-a43246797dc267fb6`, base `2ee4d025e`.

Commits (oldest first):

- `602c94949` chatgpt_auth: models, the plan's own list of models
- `fdc480c33` settings: a ChatGPT sign-in ends with a model picked from the plan's list
- `849fc292b` docs: the plan's models, ai.planModel, and what is a guess about OpenAI

Nothing was pushed, merged or deployed. No network was used except one plain fetch of each of the two public OpenAI pages the job names. Nothing of the founder's was in those requests. I did not sign in to ChatGPT, did not read the real credentials file and did not touch the keyring.

## Diff

```
$ git diff --stat 2ee4d025e..HEAD | tail -1
 9 files changed, 880 insertions(+), 150 deletions(-)
$ git diff --name-only 2ee4d025e..HEAD
docs/agents/ai.md
dots/.config/quickshell/koompi/modules/common/Config.qml
dots/.config/quickshell/koompi/modules/common/Persistent.qml
dots/.config/quickshell/koompi/modules/settings/ai/ChatGptProvider.qml
dots/.config/quickshell/koompi/modules/settings/ai/endpoint-form.js
dots/.config/quickshell/koompi/scripts/ai/chatgpt_auth.py
dots/.config/quickshell/koompi/services/ChatGptAccount.qml
tests/test_ai_chatgpt_auth.sh
tests/test_ai_settings_providers.sh
```

These are the nine files the job owns. None of the founder's nine uncommitted files is in the diff: `docs/manual/03-desks.md`, `docs/navigation.md`, `hyprland/lib/init.lua`, `hyprland/variables.lua`, `WindowActionsMenu.qml`, `Workspaces.qml`, `BarConfig.qml`, `TaskViewContent.qml` and `test_desk_walk_bounded.sh`. The worktree is clean.

## Changes, by file and line (HEAD)

QML paths are under `dots/.config/quickshell/koompi/`.

### `scripts/ai/chatgpt_auth.py` (452 lines)

- `:41`: `API = KOOMPI_CHATGPT_API or https://api.openai.com/v1`. Tests point it at 127.0.0.1, and it goes through `checked_url` like every other URL.
- `:130-138`: `request(url, form=None, bearer=None)` sends the token as an unredirected `Authorization: Bearer` header, so a redirect never carries it. The body is always a dict.
- `:255` `access_token()`: a fresh token, refreshed under the lock, that needs the plan scope. It is shared by `token` and `models`.
- `:276` `listed_models(body)`: keeps the `models[]` entries with `visibility == "list"`, in OpenAI's order, as `{slug, name}`. The name is `display_name`, or the slug when there is no display name. A listed entry without a slug is an error.
- `:293` `cmd_models()`: `GET {API}/models` with the bearer, and prints the JSON list. Exits:
  - 0: the list was printed
  - 4: 401, or not signed in (sign in again)
  - 3: no plan scope
  - 5: OpenAI unreachable
  - 1: any other status, or a malformed body
- `:437`: `models` is added to `COMMANDS`, and to the usage line and docstring (`:10`, `:14-15`).

### `services/ChatGptAccount.qml` (252 lines)

- `:33-42` new properties:
  - `models` (`[{slug, name}]`)
  - `modelsKnown`
  - `modelsProblem`
  - `readonly modelsLoading`
  - `readonly manageUsageUrl: "https://chatgpt.com/settings/usage"`
  - `noteDue`
- `:66` `refreshModels()`: reads the list again if it isn't already being read.
- `:96` `dismissNote()`: clears `noteDue`.
- `:107` `modelsProblemFor(exitCode)`: plain words for each exit.
- `:113` `_fetchModels()`, `:123` `_clearModels()`.
- `:129` `_statusRead()`:
  - A change of account (email plus plan usage) clears the list, so one account's models never show for another.
  - A sign-in made now asks for the list. It sets `noteDue` unless `Persistent.states.ai.planNoteShown`.
- `:156` `_modelsRead()`:
  - It drops an answer that belongs to an account no longer signed in.
  - On exit 4 it reads the status again.
- `:235` `modelsProc`.

### `modules/settings/ai/endpoint-form.js` (147 lines)

- `:113` `planEntry(modelId, name)` returns `{model, name: name || model, endpoint: <chatgpt responses>, api_format: "responses", auth: "chatgpt", requires_key: false, icon: "openai-symbolic"}`.
- `:129` `withPlanModel(entries, modelId, name)`:
  - It leaves exactly one plan entry, at the first plan entry's index, or at the end if there was none.
  - Every non-plan entry stays as it was.

### `modules/common/Config.qml`

- `:178` `ai.planModel: ""`: the slug picked; `""` when none is picked.

### `modules/common/Persistent.qml`

- `:72` `ai.planNoteShown: false`.

### `modules/settings/ai/ChatGptProvider.qml` (307 lines)

- `:25` `picked`: `ai.planModel`, lower-cased. If that is empty, it falls back to the first plan entry the user typed before this job.
- `:36` `listState`: one of `""`, `loading`, `list` or `failed`.
- `:40` `offered`.
- `:42` `otherPlanModels`: the plan entries the list on screen does not hold.
- `:51` `pick(slug, name)`:
  - It refuses `remote`, `local`, or a slug a non-plan entry already has.
  - Otherwise it sets `ai.planModel` and `extraModels = withPlanModel(...)`.
- `:65` `removePlanModel(index)`: also clears `planModel` when it removes the picked entry.
- `:71` `onListStateChanged`: `modelFade.restart()`.
- `:72`: the page reads the list each time the window shows.
- `:73`: `planNoteShown` is written only once the note has been on screen.
- `:80-106` the two animations:
  - `modelFade`: the model area's opacity, from 0 to 1.
  - `noteLeave`: the note's opacity, from 1 to 0, then `dismissNote()`.

  Both run on `Appearance.animation.elementMoveFast`.
- `:165` Manage usage: `Qt.openUrlExternally(ChatGptAccount.manageUsageUrl)`, while signed in.
- `:182-306` the model area:
  - the first-sign-in note with Got it (`:191`)
  - the state line, with Try again (`:208`)
  - the plan's list as radio rows, by display name (`:233`)
  - the typed id with Use, only when the list fails (`:249`)
  - the plan entries not in the list, each with Remove (`:276-305`)

### `docs/agents/ai.md`

- `:80-100`: the ChatGPT plan bullets are rewritten, and "The plan's models" is new. It covers:
  - the command and its exits
  - the account's properties
  - the pick and the entry's shape
  - the fallback, sign-out and existing users
  - what is confirmed and what is a guess

### Tests

- `tests/test_ai_chatgpt_auth.sh`: the `models` cases:
  - the list filtered to `visibility: list`, in order, display name or slug
  - 401 gives exit 4, 500 gives exit 1 and names the status, down gives exit 5
  - a plain-http API is refused, and so is a request with no plan scope
  - signed out, it exits without a request
  - the token is never printed
  - a proxy canary catches anything that tries to leave the machine
- `tests/test_ai_settings_providers.sh` (rewritten probe). Its checks:
  - a static check that the three files hard-code no model id
  - a fake `/v1/models` on 127.0.0.1 that answers ok, ok, 500, down, ok, ok
  - the real ExtraModels and ModelPicker on the same config
  - the FrameAnimation-sampled fade, with Reduce Motion off and on
  - shell-side checks of `config.json`, `states.json`, the opener log, the server log, the canary and the absence of tokens

## Fail before, pass after

Each test was run against the base code, with only the test from HEAD. Logs are in `/home/userx/.tmp/D-handoff/`.

- `failbefore-chatgpt_auth.log` (base helper, rc=1):
  ```
  FAIL: a 500 does not name the status: usage: chatgpt_auth.py {login|token|status|logout}
  FAIL: models on a 401 exited 2
  FAIL: models with OpenAI down exited 2: usage: chatgpt_auth.py {login|token|status|logout}
  FAIL: models when signed out exited 2 or asked for the list
  ```
- `failbefore-settings_providers.log` (base QML, rc=1):
  ```
  DEBUG qml: FAIL timed out waiting for config, keyring and sign-in status read
  FAIL: the Providers probe did not pass
  ```
- `failbefore-nofade.log` (HEAD with only `onListStateChanged: modelFade.restart()` removed, rc=1). The first frame is already the end in all three cases:
  ```
  MOTION list to failed: 2ms=1.000 (animation clock; median frame ? ms; wall clock 3 ms)
  FAIL list to failed: the first frame after the switch is not the end (it fades, no snap)  got=false want=true
  FAIL list to failed: frames in between  got=false want=true
  MOTION failed to loading, Reduce Motion off: 12ms=1.000 ...
  MOTION failed to loading, Reduce Motion on: 16ms=1.000 ...
  PROBE FAILED 6
  ```

Pass after (HEAD, both through `heavy.sh`, rc=0):

```
ok: chatgpt sign-in, token refresh under a lock, scope and error exits, private store, the plan's model list
ok   providers: sign-in failure then success, the note once, the plan's list picked twice, the list failing (500, down) to Try again and a typed id, the fade with Reduce Motion off and on, sign-out keeps the pick, Manage usage, keys, a custom endpoint; no token printed, nothing but 127.0.0.1 (helper calls: login=3 logout=1 models=6 status=5 )
```

The providers probe ran 78 PASS lines. Some of them, mapped to the acceptance list:

- `the plan's listed models by name, in the server's order got=["Probe Pro","Probe Mini","gpt-probe-raw"]`
- `a model the server does not list for display is absent got=null`
- `one plan entry: the pick, by its display name, on the plan`
- `/model offers the pick by name, with Using ChatGPT plan got=[true,"Probe Pro",true]`
- `still one plan entry, the new one ... got=[["gpt-probe-raw","gpt-probe-raw"]]`, and `the user's own endpoint is still as it was`
- `the page says why got="Couldn't read your plan's models. Try again."` (500), and `the page says why got="Couldn't reach OpenAI. Check your connection and try again."` (down)
- `Try again and the typed id are offered, the list is gone got=[true,true,0]`
- `signed out ... the list is gone got=[[],false,0]`, and `the pick and its entry stay got=["gpt-probe-mini",["gpt-probe-mini"]]`
- `no note the second time got=[false,false]`. The shell side also checks `states.json` for `planNoteShown: true`.
- The opener log is exactly `https://chatgpt.com/settings/usage`, through the xdg-open stand-in and every other opener Qt may pick.
- No token appears outside the stand-in's own `credentials.json`: not in `qs.log`, not in the helper's printed output, not in the config.
- The fake server's log is five `{"path":"/v1/models","authorization":"Bearer at-probe-1"}`. The proxy canary's log is empty.
- An existing user: `an existing user's typed plan model is listed with Remove`, `the existing user's typed model shows as the one picked got=[false,true,false]`, and `and nothing was written for it got=["",2]`.

## Motion: the two proofs

What switches visibly is the model area when its state changes (loading, list, failed), and the note when Got it is pressed. Both use `elementMoveFast`: 200 ms, or 100 ms (`snap`) with Reduce Motion.

1. **Sampled test.** This is a FrameAnimation in the probe, sampling the model area's opacity on the animation clock every frame. It fails on the old code (above) and passes on HEAD:
   ```
   MOTION list to failed: 2ms=0.000 3ms=0.191 9ms=0.397 21ms=0.577 39ms=0.732 55ms=0.838 71ms=0.902 88ms=0.945 105ms=0.970 122ms=0.985 138ms=0.994 155ms=0.999 172ms=1.000 (animation clock; median frame 17 ms; wall clock 3,5,10,23,41,57,73,91,108,124,143,157,174 ms)
   MOTION failed to loading, Reduce Motion off: 3ms=0.216 20ms=0.420 37ms=0.597 54ms=0.747 70ms=0.848 87ms=0.908 104ms=0.948 120ms=0.973 137ms=0.987 154ms=0.995 170ms=0.999 (animation clock; median frame 17 ms; wall clock 4,21,38,55,71,88,105,122,141,155,171 ms)
   MOTION failed to loading, Reduce Motion on: 14ms=0.385 30ms=0.732 46ms=0.905 63ms=0.969 80ms=0.994 96ms=1.000 (animation clock; median frame 16 ms; wall clock 16,35,48,64,81,98 ms)
   ```
   - It lands at 172 ms and 170 ms, within the 200 ms budget plus one frame, and at 96 ms with Reduce Motion, within 100 ms.
   - Every row rides the same value on every frame.
   - The first frame after the switch is not the end, so the switch fades instead of snapping.
2. **Frame sequence** (`/home/userx/.tmp/D-handoff/shots-dark/frame-01.png` … `frame-16.png`). These are taken on the real shell in headless KWin, back to back with `shellshot.sh` around a list-to-failed switch. The stand-in helper answers 500 after 1 s and stamps the moment it exits.
   - **The real spacing between shots is 120-138 ms, median about 128 ms.** Each kwinshot takes 119-138 ms from start to end. That is longer than half the fade, so the sequence shows the ends of the fade plus one frame in between. The sampled test carries the timing, as section 8 of the design doc allows.
   - The helper exited at t=0.
   - frame-08 was taken between -101 ms and +26 ms. It still shows the list.
   - **frame-09** was taken between +26 ms and +163 ms. It shows the failed state at **0.734** of its settled ink: the model area's mean difference from the page background, measured against `06-failed.png`. The crops show the text and the Try again button visibly dim.
   - frame-10 was taken between +164 ms and +290 ms, and frames 11-16 later. They are all at 1.000.
   - The measuring script is `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/D-frame-opacity.py`. The timestamps are in `.../scratchpad/D-shots/ctl-dark/times`.

## Screenshots

These are the real shell from a scratch copy of the branch's tree, in headless KWin at 1920x1200, through `shellshot.sh`.

- The stand-in for `KOOMPI_CHATGPT_AUTH` answers `status`, `login` and `models` from flag files, with no network.
- `xdg-open` on PATH is a stand-in that only logs.
- The config holds a plan model typed by hand the old way (`GPT-Probe-Mini`, `auth: chatgpt`) and the user's own `home-box` endpoint.

There are three runs:

- `/home/userx/.tmp/D-handoff/shots-dark/`: the default palette.
- `/home/userx/.tmp/D-handoff/shots-light/`: N04's matugen light `colors.json`, seeded into `$XDG_STATE_HOME/quickshell/user/generated/` with a `run:` step, then the shell reloaded.
- `/home/userx/.tmp/D-handoff/shots-km/`: `language.ui: km_KH`, with a Khmer file for this page's strings seeded into `$XDG_CONFIG_HOME/koompi/translations/` and the shell reloaded. The translations are mine and are placeholders for a translator.

I looked at all 37 PNGs:

- 7 states in each of the three runs.
- 16 frames. I looked at them as one contact sheet of whole frames, plus 2x crops of frames 07-12.

`qs.log` in all three runs has no TypeError, ReferenceError, Binding loop, Cannot assign, "is not a type" or "not installed".

| Shot | What I saw (dark, light, Khmer) |
|---|---|
| `01-signed-out` | ChatGPT plan with Continue with ChatGPT. Under it, "Models in the chat's model list:" and `GPT-Probe-Mini` with Remove: an existing user's entry stays visible and removable while signed out. |
| `02-signing-in` | "Finish signing in in your browser.", Open the page again and Cancel. The typed entry is still listed. |
| `03-loading-note` | Signed in as sokha@example.com, Manage usage and Sign out. The note "You're using your ChatGPT plan" has its body on two lines and Got it. "Reading your plan's models…", and the typed entry under "Models in the chat's model list:". |
| `04-list-note` | The note, then "Pick the model the chat uses with your plan." and three radio rows by display name: Probe Pro, Probe Mini, gpt-probe-raw. **Probe Mini is checked**: the old `GPT-Probe-Mini` entry matches slug `gpt-probe-mini` case-insensitively, so it is not listed again apart. |
| `05-list` | After Got it, the note is gone and the list moves up. |
| `06-failed` | "Couldn't read your plan's models. Try again." in the error colour, with Try again. The Model id field has Use, which stays disabled while the field is empty. The typed entry is still listed with Remove. |
| `07-no-plan` | "Signed in as …, but this sign-in doesn't include plan usage." in red, wrapped to two lines in English and in Khmer. No list, no note, no field. The typed entry stays. |

Notes:

- **Light.**
  - The note is the existing `NoticeBox` (primary container, cyan in this palette) with dark text, and reads clearly.
  - The checked radio is the primary colour.
  - The error lines are red on the light surface.
  - Nothing is left in a dark colour.
- **Khmer.**
  - Every new string wraps or fits. Nothing clips: the subscript consonants (ម្រោង, ប្រើ, ព្យាយាម) are whole, including at `pixelSize.smaller`, which I checked in a 2x crop of `04-list-note`.
  - The note body wraps to two lines.
  - The Got it button (យល់ហើយ) and Try again (ព្យាយាមម្ដងទៀត) size to their text.
  - In `07-no-plan`, the two-line Khmer subtitle and the heading under it sit close but do not touch.
- **Shown that has nothing to do with this job.**
  - "The keyring is locked…": the headless run has no keyring.
  - The LiteRT row is cut off at the top because the page was scrolled to put ChatGPT plan near the top.
  - Strings I did not seed stay English in the Khmer run: "Finish signing in in your browser.", "Open the page again", "Cancel", "Edit", "Add endpoint" and "API keys".

## Full suite

Command: `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on HEAD `849fc292b`. Log: `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/D-suite.log`.

```
234 passed, 2 skipped, 5 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_overview_tiling.sh test_settings_knobs_read.sh test_shell_services.sh test_translation_keys.sh
```

The baseline on `a47974515`/`2ee4d025e` was 237 passed, 2 skipped, 2 failed. The failures, one by one:

- `test_audiod_no_socket.sh` and `test_shell_services.sh`: "audiod does not build", as in the baseline.
- `test_translation_keys.sh`: expected. These are the nine new strings listed below, and the lead adds the keys:
  ```
  FAIL: 9 Translation.tr literal(s) have no key in en_US.json:
  ```
- `test_overview_tiling.sh`: `FAIL: dragging alpha's tile onto the new-desk slot left it on desk '1'`. This is the known drag flake; this job touches nothing in the overview. I re-ran it alone through `heavy.sh` on the same HEAD and it passed, rc=0: `ok drag: alpha's tile dropped on the new-desk slot moved the window to desk 2 without following`. Log: `.../scratchpad/D-overview-rerun.log`.
- **`test_settings_knobs_read.sh`: new, and caused by this job.**
  ```
  Settings writes these config paths and nothing reads them back:
    ai.planModel
  ```
  - The test counts a reader only outside `modules/settings` and `Config.qml`. On D alone, `ai.planModel` is read only by the Settings page, for which row is checked. What reaches the chat is the plan entry in `ai.extraModels`.
  - Its real reader is job E's `AutoRoute.qml`, which reads `Config.options.ai.planModel`, so the test passes once E is on top.
  - I did not add a token reader in `ChatGptAccount.qml` to get past the test. I also did not edit the test, which is not one of my files.
  - The lead can choose one of:
    - land D and E together
    - add `ai.planModel` to `ALLOWED` in `tests/test_settings_knobs_read.sh` until E lands, with the reason "read by AutoRoute (job E)"
    - tell me to add a reader

## Strings

These go through `Translation.tr`. `translations/*.json` is not edited, so `test_translation_keys` flags exactly these nine (seen in the suite) until the lead adds the keys.

Added, and new to `en_US.json` (9):

- `You're using your ChatGPT plan`
- `Questions you send with a ChatGPT model use your plan and go to OpenAI. That is between you and OpenAI, separate from KOOMPI.`
- `Reading your plan's models…`
- `Pick the model the chat uses with your plan.`
- `Couldn't read your plan's models. Try again.`
- `Your plan lists no models to pick from.`
- `ChatGPT asks you to sign in again.`
- `Not in your plan's list now:`
- `Use`

Newly used in these files, with keys that already exist: `Got it`, `Try again`.

Orphaned: these are no longer used anywhere in the shell, so their keys can go:

- `Add`
- `Add a model to use it in the chat.`

## Confirmed or guessed (OpenAI)

I re-read both pages for this job: developers.openai.com/siwc/models and /siwc/ui-ux-guidelines.

| What | Status | Where it lives |
|---|---|---|
| `GET https://api.openai.com/v1/models` with the access token as a Bearer | confirmed (models page) | `chatgpt_auth.py:293` |
| The answer is `{ "models": [...] }` | confirmed (models page) | `listed_models` |
| Show only entries with `visibility: "list"` | confirmed (models page) | `listed_models` |
| Show `display_name`, send `slug` as the model id | confirmed (models page) | `listed_models`, `pick()` |
| Read the list again when the account changes | confirmed (models page) | `_statusRead` |
| Manage usage opens `https://chatgpt.com/settings/usage` | confirmed (UI/UX page) | `manageUsageUrl` |
| A note on the first sign-in only, with one action, "Got it" | confirmed (UI/UX page) | `planNote`, `planNoteShown` |
| No paging (one answer holds the whole list) | guess | not handled |
| 401 means sign in again; any other non-200 is a plain failure | guess beyond 200 and 401 | `cmd_models` exits |
| `visibility` values other than `"list"` (hidden ones) | guess: anything else is skipped | `listed_models` |
| `display_name` is always present | guess: the slug stands in | `listed_models` |
| The usage-limit error codes on a chat request | unknown; job E's concern | not touched |

## A paragraph for `docs/navigation.md`

The lead adds this after the founder commits. A fitting place is after line 40, the assistant's model picker:

> A ChatGPT plan model reaches the picker from Settings, AI, ChatGPT plan. After a sign-in with plan usage, the page lists the models the plan offers, from OpenAI's own list, by display name. The one picked becomes `ai.planModel` and the single `ai.extraModels` entry with `auth: "chatgpt"`, and `/model` and the picker show it with "Using ChatGPT plan". Nothing in the shell names a ChatGPT model. When the list can't be read, the page says why, offers Try again, and takes a model id typed by hand. Signing out keeps the pick. The page's state (reading, the list, failed) changes on an `elementMoveFast` fade, and the first-sign-in note leaves on the same fade.

## Names E reads

- `Config.options.ai.planModel` (string): the slug picked, as OpenAI spells it; `""` when none is picked. If it is empty, a plan entry typed before this job may still exist; use the entry.
- `Config.options.ai.extraModels`: at most one entry has `auth: "chatgpt"`:
  `{model: <slug>, name: <display name or slug>, endpoint: "https://api.openai.com/v1/responses", api_format: "responses", auth: "chatgpt", requires_key: false, icon: "openai-symbolic"}`.
  ExtraModels registers it under the lower-cased slug.
- `ChatGptAccount` properties:
  - `models` (`[{slug, name}]`, OpenAI's order)
  - `modelsKnown`
  - `modelsProblem`
  - `modelsLoading`
  - `planUsage`
  - `signedIn`
  - `email`
  - `manageUsageUrl`
  - `noteDue`
- `ChatGptAccount` functions:
  - `refreshModels()`
  - `dismissNote()`
  - `modelsProblemFor(exitCode)`
- `Persistent.states.ai.planNoteShown` (bool).
- `chatgpt_auth.py models`: a JSON list on stdout. Exits: 4 sign in again, 3 no plan scope, 5 unreachable, 1 other.

## An existing user

A plan entry typed by hand before this job, with no `ai.planModel`, keeps working, and nothing is written until the user picks.

- If the plan's list holds that slug (case-insensitively), its row shows as the one picked (`picked` falls back to the first plan entry).
- If the list does not hold it, it shows apart, under "Not in your plan's list now:", with Remove.
- The user's own endpoints are never touched.

## What the founder should watch for, with a real account

- Whether the real `/models` answer has `models[].slug`, `display_name` and `visibility: "list"` as the page says, and which other `visibility` values appear.
- What a 403 or an expired-plan answer looks like. Today anything but 200 and 401 is "Couldn't read your plan's models. Try again."
- Whether the list pages. Only the first answer is read.
- The usage-limit codes on a chat request, for E.
- That a legacy typed plan entry whose slug differs only by case shows as picked.

## Deviations and things I could not do

- **The note's button says "Got it", not "OK".** OpenAI's UI/UX page names the action "Got it", and the job said "OK". I followed OpenAI. Changing it is a one-word edit at `ChatGptProvider.qml:203`.
- **The typed field shows only when the list fails** (`listState == "failed"`). It is not offered while signed out, or while signed in without plan usage. A typed entry from before still shows with Remove in every state.
- **"Use" replaces "Add"** for the typed id, because it now picks the plan model instead of adding one of many.
- **`planNoteShown` is written only when the note has actually been on screen** (the page open and the window visible). It is not written at sign-in, so a sign-in finished while Settings is hidden still shows the note once.
- **A slug that a non-plan entry already has is refused** with "That model is already in the list." Picking it would register two entries under one id.
- **The screenshot harness used a scratch copy of the shell with an extra `IpcHandler`** (`shotChatgpt`: signIn, refresh, models, gotIt, reveal), so the states could be driven without a pointer. It is not in the branch.
- **`test_settings_knobs_read.sh` fails on this branch alone** (`ai.planModel` has no reader outside Settings until E). The fix belongs either in that test, which I don't own, or in E. See "Full suite" above.
- Apart from that, no file outside the nine was needed.
- The Khmer strings in the screenshots are my placeholders, seeded only into the scratch run. A translator should do the real ones.
