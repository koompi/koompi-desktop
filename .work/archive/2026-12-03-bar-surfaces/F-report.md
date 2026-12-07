# Job F report: the assistant window says less

Worker F. Worktree `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a4f2f1f52d2263dd2`, branch `worktree-agent-a4f2f1f52d2263dd2`, base `7751c1963` (confirmed).

Only what is drawn changed. No model, route, memory, approval or tool behaviour changed.
`services/ai/ToolRunner.qml` is untouched: 438 lines, as at base. `AiMessage.qml` went from 577 lines to 551.

## Commits

Seven commits on `worktree-agent-a4f2f1f52d2263dd2`, oldest first. None is pushed or merged. The seventh, `b8c35a3d0`, carries the lead's two calls; see the addendum at the end.

| Commit | Subject | Files |
|---|---|---|
| `0c00b49db` | chat: an answer says what its tools did in words, and marks only an empty lookup | AiMessage, ToolCallLine (new), MessageGroundingHeader, grounding.js |
| `623694005` | chat: the model is named once, on the composer, and the pill comes only for trouble | ChatStatusBar, ChatTranscript, ChatComposer, AiChat |
| `0673eb26e` | chat: the agent's task is a quoted line, and no label says None or 0.00 | MessageCodeBlock, MessageSourceRow |
| `efd5f68f7` | docs: where the assistant names its model, and how to see a tool call | docs/manual/09-the-assistant.md |
| `bee5e1374` | tests: the assistant window draws the name once, tool calls in words, marks only after a lookup | tests/test_assistant_plain_lines.sh (new) |
| `b4f658c52` | chat: rows stop at the pill's edge, and the newest message stays in view | ChatTranscript, tests/test_assistant_plain_lines.sh |
| `b8c35a3d0` | chat: an unscored source backs nothing, the meter goes, and a fenced call's line says Details | MessageGroundingHeader, MessageSourceRow, grounding.js, ToolCallLine, docs/manual/09-the-assistant.md, tests/test_assistant_plain_lines.sh (now 635 lines) |

I made `b4f658c52` after the first screenshot round (see "Found late, fixed" under Checks). The final test run, the final screenshots and the final suite are all on `b4f658c52`.

`git diff --stat 7751c1963..HEAD | tail -1`:

```
 12 files changed, 967 insertions(+), 170 deletions(-)
```

`git diff --name-only 7751c1963..HEAD`. None of the founder's nine files is in it.

```
docs/manual/09-the-assistant.md
dots/.config/quickshell/koompi/modules/koompi/aiChat/AiChat.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/AiMessage.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/ChatComposer.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/ChatTranscript.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/MessageCodeBlock.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/MessageGroundingHeader.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/MessageSourceRow.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/ToolCallLine.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/composer/ChatStatusBar.qml
dots/.config/quickshell/koompi/modules/koompi/aiChat/grounding.js
tests/test_assistant_plain_lines.sh
```

Every path is in F's list. `ThinkingIndicator.qml` (B's) is not touched, and nothing under `translations/` is touched. The work tree is clean.

## What changed and why

Paths are under `dots/.config/quickshell/koompi/modules/koompi/aiChat/`.

### 1. The name, once

- **`composer/ChatStatusBar.qml`**
  - `:21` adds `routeHost`.
  - `:159` reparents the first row (dot, name, where it runs) into that host. E's `routeSwap` fade is untouched.
  - `:30` names the model by its readable `name`, where base used the raw id first.
  - The "% full" count and its separator are gone. The `ContextMeter` under the transcript (`AiChat.qml:117`) already shows the fill, with the token counts in its tooltip.
- **`ChatComposer.qml`**
  - `:28` adds `modelSlot`.
  - `:327-334` replaces the old model chip, an `ApiInputBoxIndicator` that named the model a second time, with an empty `RowLayout` slot (`modelSlotRow`).
- **`AiChat.qml:105`** passes `routeHost: composer.modelSlot`, so the name is drawn once, on the composer's button.
  - A click on it opens the picker, as before (`onModelPickerRequested`).
  - While the picker is open, the outside-press catcher (`AiChat.qml:78`) closes it, as before.
- **`ChatTranscript.qml`**
  - `:99-111`: the pill shows only when `statusBar.trouble` is set: unreachable, no key, signed out, or stalled with Stop.
  - The pill's fade and the list's top margin (`:147`) are driven by one value, `shown`, on the `elementResize` role. So the list starts under the pill.
  - `:149` the list clips (`clip: true`), so a row scrolled past its top is not drawn beside or under the pill. The other Intelligence panes' lists already clip. Tooltips are `ToolTip` popups and are not cut.
  - `:161, 188-195`: when the list's height changes (the pill coming or going, or a window resize), a reader who was at the newest message stays there.
  - Base set the ListView's content `topMargin` instead. Rows scrolled under an always-on pill, which is the overlap the founder saw.
  - The pill's shadow, its colour switch and its separate height `Behavior` are gone; they were three more progresses on the same switch.
- **Another model's answer**: the timestamp (`AiMessage.qml:541-546`) and the header identity (`MessageGroundingHeader.qml:21-47`) name the model only when it differs from `Ai.currentModelId`.

### 2. Tool calls

- **`ToolCallLine.qml`** (new, 165 lines) draws one sentence per call through `Translation.tr`, with the key value in it (`say()`, `:49-75`).
  - It is a `RippleButton`: `Accessible.Button`, named by the sentence and described "Show the call" or "Hide the call". It is on the Tab chain and has a focus ring.
  - A click, Space, or Return/Enter toggles the raw `name arguments` under it. It is closed by default.
  - Opening and closing run on one `progress` value (`elementResize` role), which drives the body's height, its fade and the chevron's turn.
- **`AiMessage.qml:367-375`** replaces the old `called %1 %2` text with a Repeater of these lines.
- Approval cards are untouched: `MessageCodeBlock`'s `ApprovalCard` loader is as at base.

**Tools and their sentences.** `%1` is the key value, with whitespace folded. The sentences come from `ToolCallLine.qml:49-75`.

| Tool | Sentence |
|---|---|
| `set_owner_name` | Saved your name: %1 (`name`) |
| `remember` | Remembered: %1 (`text`; the key already existed) |
| `recall` | Looked in memory for: %1 (`query`) |
| `search_web` | Searched the web for: %1 (`query`) |
| `fetch_url` | Read the page: %1 (`url`) |
| `get_shell_config` | Read the %1 settings (`section`), or "Read the settings" with no section |
| `switch_to_search_mode` | Switched to web search |
| `ask_agent` | Asked the agent: %1 (`task`), or "Details" when the message already shows the task in its fence (`b8c35a3d0`) |
| `run_shell_command` | Ran a command: %1 (`command`), or "Details" when the fence shows it |
| `set_shell_config` | Changed a setting: %1 (`key = value`), or "Details" when the fence shows it |

**Tools left on the generic line, "Used %1":**
- `browser` reads "Used the browser".
- `desktop` reads "Used the desktop".
- Any tool not in the table (a future or plugin tool) reads "Used" plus its name, with underscores turned into spaces.
- Any tool from the table whose key value is empty also reads "Used" plus its name.

### 3. The agent task

- **`MessageCodeBlock.qml:33-36, 61-80`**: once settled (not pending, not being edited), a fence the tool layer wrote for approval is drawn as a quoted line, unless it is a `command` fence. That covers the `agent`, page, setting and browser/desktop fences. The quoted line is a 3 px bar and the wrapped sentence, with no header and no line numbers.
- A `command` fence stays code.
- **`:37-42`**: a language the highlighter does not know keeps its own name instead of "None", and a fence with no language gets no label (`visible: text.length > 0`).

### 4. The mark

- The code is in **`MessageGroundingHeader.qml:24-28, 48-62`** and **`grounding.js:152`** (`isLookup`).
- **The rule, in one sentence:** "Nothing backed this answer" shows when the turn ran a lookup (`search_web`, `fetch_url`, `ask_agent` or `browser`) and the answer's sources give it no grounding.
- **The fields it reads:**
  - the answer's `sources`, copied with `Array.from` first: a stored list reads back as a Qt sequence, and base's `computeGrounding` returned null for it;
  - the answer's `content`;
  - `role`, `toolCallId`, `functionResponse` and `functionName` on each message between the answer and the person's message before it;
  - the answer's own `toolCalls` (an `ask_agent` call marks the agent).
- The answer's own message is found by object identity in `Ai.messageIDs` and `Ai.messageByID`. `Ai.idForMessage()` cannot find it: it makes a fresh random id on every call.
- **What the data cannot tell apart:**
  - Memory `recall` and auto-recall record no source. A recall that came back empty looks the same as one that backed the answer, so recall does not count as a lookup.
  - A declined `ask_agent` still leaves a result message, so it counts as a lookup. No field says "declined"; only the result text does.
  - The browser counts only because a successful http step records a source.

### 5. Scores

- **`MessageSourceRow.qml:25`**: a score that is absent, not finite, or rounds to 0.00 is hidden. The kind stays ("AGENT"), and the accessible name says "unscored".

### 6. The manual

- **`docs/manual/09-the-assistant.md:13-27`** adds a section, "Reading an answer". It says:
  - where the name is, and what the dot and the place mean;
  - that an answer from another model names that model;
  - that the strip at the top shows only for trouble;
  - that each tool call is one line, opened with a click, or with Tab then Space or Enter;
  - when "Nothing backed this answer" shows.
- `test_manual_references` passes.

### Also

- **`AiMessage.qml:104, 147, 315, 317`**: a delegate whose message is gone (after a reload) no longer logs a `TypeError` or "Unable to assign [undefined]". Base logged these too, and they failed the new test's clean-log check.

## Translation.tr strings

I did not edit `translations/`.

Updated for `b8c35a3d0`. `test_translation_keys` now lists exactly these 18 as having no key. Output: `/home/userx/.tmp/F-handoff/translation-keys-final.out`; the earlier list of 20 is in `translation-keys.out`.

"Asked the agent", "Ran a command" and "Changed a setting" are no longer used. They never had keys, so they are not orphans in `translations/`; they simply leave the list. "Details" is new: `en_US.json` has no "Details" key, and no other file uses the string.

The extractor diff against base, from the repo's own `translation-manager.py` through `strings.py`:

| Added (18) | Where |
|---|---|
| "A lookup ran for this answer and found nothing to back it." | MessageGroundingHeader, tooltip of the mark |
| "Asked the agent: %1" | ToolCallLine |
| "Changed a setting: %1" | ToolCallLine |
| "Details" | ToolCallLine, where the message already names the action (new key) |
| "Hide the call" | ToolCallLine, accessible description |
| "KOOMPI AI" | MessageGroundingHeader, identity with no locality |
| "Looked in memory for: %1" | ToolCallLine |
| "Ran a command: %1" | ToolCallLine |
| "Read the %1 settings" | ToolCallLine |
| "Read the page: %1" | ToolCallLine |
| "Read the settings" | ToolCallLine |
| "Saved your name: %1" | ToolCallLine |
| "Searched the web for: %1" | ToolCallLine |
| "Show the call" | ToolCallLine, accessible description |
| "Switched to web search" | ToolCallLine |
| "Used %1" | ToolCallLine |
| "the browser" | ToolCallLine, fills "Used %1" |
| "the desktop" | ToolCallLine, fills "Used %1" |

| Orphaned (6) | Was in |
|---|---|
| "%1 of %2 tokens used\nInput %3 - output %4\nOlder turns are summarised past %5" | ChatStatusBar's "% full" tooltip |
| "%1% full" | ChatStatusBar |
| "Answering: %1\nClick to switch model" | ChatComposer's old model chip |
| "No source, no retrieval and no tool backed this turn, so there is no grounding to report." | MessageGroundingHeader's old tooltip |
| "called %1 %2" | AiMessage |
| "unknown model" | MessageGroundingHeader |

Khmer note for the lead's translations: "%1" in the tool sentences is the user's own value (a name, a query, a URL), so it stays untranslated inside the sentence.

## Confirmed or guess, for OpenAI items

- F added no OpenAI claim and sent nothing to OpenAI.
- The sign-in pill's strings ("Sign in to ChatGPT to use %1", "Continue with ChatGPT", "Using ChatGPT plan") are E's and unchanged. F only puts the model's readable name in place of the raw id.
- The test's plan model is a fixture on 127.0.0.1, with the `KOOMPI_CHATGPT_AUTH` stand-in. The real credentials file and the keyring were never read.

## The paragraph for `docs/navigation.md`

`docs/navigation.md` is one of the founder's nine files, so I did not touch it. I propose this replacement for line 40, the sentence that begins "The window's Chat pane is the full chat":

> The window's Chat pane is the full chat from `modules/koompi/aiChat/` in one centred column: the transcript with its approval cards, and the composer with its slash commands, its attachments and its model button. The model button carries the status line's first row (the reachability dot, the model's readable name, and where it runs), and a click on it opens the model picker. The status pill above the transcript appears only when something needs doing (the model is unreachable, needs a key, needs a sign-in, or has stalled), and the transcript starts under it. Each tool call in an answer is one plain line that opens the raw call on a click, `Space` or `Enter`. Threads, Memory, Activity and Context are its other panes.

## Exact edits for foreign tests

Neither file is F's. Both edits were run as throwaway copies in `/home/userx/.tmp/claude-1000/-home-userx-workspace-koompi-koompi-desktop/8ef8565e-955e-4cc9-a4f0-8b666364e846/scratchpad/F-foreign/` (`setup.sh` builds a symlinked view of the worktree; `patch.py` applies the edits). The results are under "Checks" below.

`tests/test_ai_model_picker.sh:34-35`, because the composer's chip is now the status line's row:

```diff
-grep -q 'onClickedAction: () => root.modelPickerShown = !root.modelPickerShown' "$COMPOSER" \
-    || fail "the composer chip does not toggle modelPickerShown"
+grep -q 'routeHost: composer.modelSlot' "$AICHAT" \
+    || fail "the composer's model button is not the status line's model name"
```

`tests/test_ai_auto_route.sh:838`, because the status line names the model by its readable name. `guessModelName("probe-local")` gives "Probe (Local)":

```diff
-                probe.check("fade: the status line now says this computer and why", [probe.label.text, probe.name.text], ["On this computer · Offline", "probe-local"]);
+                probe.check("fade: the status line now says this computer and why", [probe.label.text, probe.name.text], ["On this computer · Offline", "Probe (Local)"]);
```

Ask needs no change. `island/pages/ask/AskView.qml:23` already names the model by its readable name, and Ask draws no tool calls and no grounding mark.

## Checks

Every nested run went through `heavy.sh`, and `shellshot.sh` took the lock itself. Outputs are in `/home/userx/.tmp/F-handoff/`.

### The failing-before test: `tests/test_assistant_plain_lines.sh`

- **Before.** The committed test (`bee5e1374`) on the base tree (`7751c1963` plus the shapes submodule) exits 1, with 34 failures and 9 ok. File: `base-plain-lines.out`. The failures are the founder's complaints:
  - the raw call: `called set_owner_name {"name": "Rithy"}`;
  - a code block headed `None`;
  - `AGENT · 0.00`;
  - the name drawn 5 times (`pill,message,message,composer,composer`);
  - a pill at rest that says `gemma4-e4b`;
  - "Nothing backed this answer" on the greeting and the other answers that had no lookup (2 in view);
  - the agent's task as a code block;
  - no tool line to open (every detail, Tab, click and key check reads `missing`);
  - the pill naming the raw id (`keyed-fixture needs an API key`).
  
  Base also logs 30+ `TypeError` / "Unable to assign [undefined]" warnings from `AiMessage.qml`. On base the wtype keys fell through to the composer and sent a message, but only to the fixture on 127.0.0.1.
- **After.** The final test on `b4f658c52` exits 0: 45 ok, 0 failures. File: `clip-after.out`. Its network line reads "curl was handed 2 address(es), every one on 127.0.0.1".
- The checks and their final readings (`readings-final.out`, the same test with its readings printed):
  - **The name, once.** `names` is "1 composer" in the founder's thread and again in the lookup thread.
  - **The pill.** At rest it is hidden, and no pill is over a message.
    - Unreachable: "Nothing is listening on 127.0.0.1:<port> | Restart it".
    - No key: "Keyed Fixture needs an API key | Set key".
    - Signed out: "Sign in to ChatGPT to use Plan Fixture | Continue with ChatGPT".
    - Then hidden again.
    - With the pill up, `overlap` reads clear, both scrolled up and at the newest message.
  - **The newest message stays in view.** At the newest message, the pill coming in and going leaves `atYEnd` true both times.
  - **Tool lines.** "Asked the agent | Saved your name: Rithy" and "Searched the web for: KOOMPI founded year".
  - **The raw call.** It is closed by default and on the Tab chain. A click opens it to `set_owner_name {"name": "Rithy"}` and a second click closes it. With the line focused, Space opens it and Return closes it. The keys are real key events, from `wtype` in the nested session.
  - **The agent's task.** It is drawn as a quoted line.
  - **No noise.** No `called`, no `{"`, no `None` header and no `0.00`, at the end and scrolled up.
  - **The mark.** Greetings and answers with no lookup carry none (0 at the end, 0 scrolled up). The empty web lookup carries it (1). "Other Fixture" is named on its own answer.
  - **The log.** It has no `TypeError` and no binding loop.

### Found late, fixed: the pill's band (`b4f658c52`)

The first screenshot frames showed a row's line ("Every source is on this machine...") drawn beside the pill. The list now started under the pill but did not clip, so a row scrolled past its top was still drawn in the pill's band, partly under it.

The test had missed this. Its overlap check trimmed every row to the list's rectangle, as if the list clipped. The same frame showed a second effect: the newest message was pushed under the bottom edge, and "Scroll to Bottom" came up.

The fix has three parts:
- the list clips;
- a reader at the newest message stays there when the list's height changes;
- the overlap check counts what is actually drawn, and four checks were added.

Before and after:
- **Before the fix** (the new test on `bee5e1374`'s code, file `clip-before.out`): exit 1, 3 failures.
  - "the list starts under the pill and clips there": got `overlap`.
  - "the pill coming in keeps the newest message in view": got `false`.
  - "the rows it pushes up are cut at the list's top": got `overlap`.
- **After the fix**: 0 failures (above).

### Motion: the sampled proof

The test samples every frame from the switch (`FrameAnimation`) and reports four things:
- whether every value starts on the same frame and lands on the same frame;
- the landing time;
- the frames in between;
- each value's start and land frame.

| Switch | Values sampled | Reading (`readings-final.out`) |
|---|---|---|
| Tool line opens | detail height, detail opacity, chevron turn | together together, lands at 134 ms, 8 frames between, starts 2,2,2 / lands 10,10,10 |
| Tool line closes | the same | together together, 135 ms, 8 frames, 2,2,2 / 10,10,10 |
| Pill comes in | pill opacity, list top | together together, 122 ms, 8 frames, 2,2 / 10,10 |
| Line opens, Reduce Motion | the same three | together together, 22 ms, 0 frames between, 1,1,1 / 1,1,1 |
| Line closes, Reduce Motion | the same | together together, 1 ms, 0 frames, 1,1,1 / 1,1,1 |
| Pill comes in, Reduce Motion | the same two | together together, 12 ms, 0 frames, 1,1 / 1,1: the whole move on the first frame (`0:0:0 12:1:53` and still after) |

- A value counts as moved or landed at 1% of its travel, so a frame's rounding is not read as motion.
- The test's pattern accepts landings up to 239 ms: 200 ms plus slack for the sampler's frame. Its label says "inside 200 ms", and every reading is far inside that.
- An earlier passing run read 129, 132, 115 ms, then 5, 1 and 12 ms under Reduce Motion (`readings-plain-lines.out`).

### Motion: frames from the nested harness

The frames are in `shots/frames/`, at 1366x768 on F's tree, through `shellshot.sh`.

**Real spacing, from the file timestamps:**
- Line-open burst: shots 269-311 ms apart, mean 289 ms.
- Pill-in burst: 277-297 ms apart, mean 290 ms.
- Pill-out burst: 267-295 ms apart, mean 285 ms.
- From the switch's IPC call to the first frame: 337, 365 and 361 ms.

So, as the backlog foresaw for spacing over 200 ms, the frames show the two ends of each move and the sampled test carries the timing.

In steady state the frames alternate between two images: the composer's text cursor blinking.

**What I saw:**
- `line-before`: the line "Saved your name: Rithy", chevron down.
- `line-open-f0` (337 ms after the call): already landed. `set_owner_name {"name": "Rithy"}` is under the sentence and the chevron is up. f1-f9 are the same apart from the cursor.
- `pill-in-f0` (365 ms): already landed.
  - The pill "Nothing is listening on 127.0.0.1:40983 · Restart it" is at the top.
  - The list starts under it; the row above is cut at the list's edge, and nothing is beside the pill.
  - The newest message ("Hello, Rithy. How can I help you today?") stays where it was, the composer's dot turns red, and no "Scroll to Bottom" button appears.
  - f1-f9 are the same apart from the cursor.
- `pill-out-f0` / `pill-gone`: the pill is gone and the rows are back where they were. `pill-gone` is the same image as the frames before the pill came.
- The first round's frames, before the fix, are kept in `shots-r1/frames` and `shots-r2-after/frames`. They show the line from the row above next to the pill and the "Scroll to Bottom" button.

### Screenshots

Each pass covers four threads, in dark then light:
- the founder's thread at its top and at its newest message;
- after only, with the raw call open (`founder-open-*`);
- the lookup thread;
- a Khmer thread;
- the no-key and unreachable pills.

| | Before (base `7751c1963`) | After (`b4f658c52`) |
|---|---|---|
| 1920x1200 | `shots/before-1920/` (12 PNG) | `shots/after-1920/` (14 PNG) |
| 1366x768 | `shots/before-1366/` (12 PNG) | `shots/after-1366/` (14 PNG) |

**Before:**
- **The name.** The pill at the top says `gemma4-e4b`. Every answer's header repeats "Gemma4 (E4B)", and the composer's chip says it again. The pill is always up, and rows scroll under it: base's test reads `overlap` with the pill up and the thread scrolled.
- **The agent's turn.** "Asked the agent, you approved it before", then a code block headed **None** with line numbers 1 and 2, then `called ask_agent {"task": ...}` in monospace.
- **The answer after it.** "AGENT · 0.00".
- **Marks.** "Nothing backed this answer" on all four answers, greetings included.
- **Raw calls.** `called set_owner_name {"name": "Rithy"}` is on its own row.
- **The Khmer thread.** Thirteen raw `called <tool> {json}` lines, with the Khmer inside JSON quotes.
- **The no-key pill.** Two rows: `keyed-fixture` and "keyed-fixture needs an API key".

**After:**
- **The name.** No pill at rest. The name is drawn once, on the composer: dot, laptop glyph, "Gemma4 (E4B)", the route mark. Headers say "KOOMPI AI · local" or "· escalated agent".
- **The agent's turn.**
  - "Asked the agent, you approved it before" (ToolRunner's own stored text).
  - The task as a quoted line with a thin bar.
  - The line "Asked the agent" with a chevron.
- **The source row.** "AGENT" with no score.
- **The name's line.** "Saved your name: Rithy", which opens to `set_owner_name {"name": "Rithy"}` (`founder-open-*`).
- **The lookup thread.**
  - "Searched the web for: KOOMPI founded year".
  - "Nothing backed this answer" on the answer it left empty, and on no other.
  - "KOOMPI AI · local · Other Fixture" on the other model's answer.
  - The bare fence has no label; the bash fence says "Bash".
- **The Khmer thread.**
  - One sentence per call, and "Used make coffee" for the unknown tool.
  - Khmer glyphs are whole, with no clipped subscripts or vowel signs.
  - **Khmer wrapping:** the long `remember` value wraps to a second line and ends in "..." (two lines at most). The long web query wraps to two lines and breaks before "ព្រមទាំង...". The chevron stays on the first line.
  - Both breaks fall at a space between Khmer phrases. The shots do not show a break inside an unspaced Khmer run. The line uses `Text.Wrap`, which leaves that to Qt's ICU line breaker.
- **The pills.**
  - "Keyed Fixture needs an API key · Set key", with "Keyed Fixture" on the composer and a red dot.
  - "Nothing is listening on 127.0.0.1:40983 · Restart it".
  - The list starts under the pill in both.
- **Dark and light** both render. In light the grounding chip and the pills use the light palette's error colours.
- **QML log.** The after passes log no QML errors. The before passes log 102 errors at 1920 and 94 at 1366 (`StringUtils.qml:92` TypeError, `AiMessage.qml` "Unable to assign [undefined]", `MessageCodeBlock.qml:243`).

### Related tests and the foreign edits

Run on `bee5e1374`, before the clip fix. All of them ran again inside the final suite.

| Test | Result |
|---|---|
| `test_assistant_window` | exit 0: "the full chat, its keys and its approval card, without the network" |
| `test_motion` | exit 0 |
| `test_private_bus` | exit 0 |
| `test_shell_off_host_services` | exit 0 |
| `test_ai_correction` | exit 0: "the owner-name correction sticks, and it is decided by the call record" |
| `test_ai_model_picker`, with the edit above | exit 0 (`foreign-test_ai_model_picker.sh.out`) |
| `test_ai_auto_route`, with the edit above | exit 0, 17 requests, every host 127.0.0.1 or 127.1 (`foreign-test_ai_auto_route.sh.out`) |

Without the edits, in the suite:
- `test_ai_auto_route` fails at exactly one check, the line above: got `"Probe (Local)"`, want `"probe-local"`.
- `test_ai_model_picker` fails at its static grep for the old chip.

Light checks:
- `test_file_length`: ok, "1049 files under cap, 29 allow-listed and not grown".
- `test_manual_references`: ok.
- `test_nested_hyprland_quiet`: ok.

### The full suite

Run with `heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 ./tests/run.sh` on `b4f658c52`, 16:54-17:31. Log: `/home/userx/.tmp/F-handoff/suite-final.log`.

```
240 passed, 2 skipped, 5 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_ai_auto_route.sh test_ai_model_picker.sh test_audiod_no_socket.sh test_shell_services.sh test_translation_keys.sh
exit 1
```

The failures:
- **`test_audiod_no_socket`, `test_shell_services`**: "audiod does not build", the baseline pair.
- **`test_ai_auto_route`**: one check, the line in "Exact edits for foreign tests". Its patched copy passes.
- **`test_ai_model_picker`**: its static grep for the old chip, the line in "Exact edits for foreign tests". Its patched copy passes.
- **`test_translation_keys`**: the 20 strings in the table, for the lead to add at landing.

Compared with the baseline:
- It is 247 tests: E's land count of 246, plus `test_assistant_plain_lines`, which passes.
- The suite log has no `TypeError` and no binding loop.
- `test_assistant_plain_lines`, `test_assistant_window`, `test_motion` and `test_ai_correction` pass in it.

The earlier suite on `bee5e1374` (`suite.log`, 13:38-14:16) read 239 passed, 3 skipped, 5 failed. The same five failed, and `test_koompi_icons_package` skipped because the Wi-Fi was down and it could not fetch its upstream release.

## Lead decisions

Items 1 and 2 are now decided and done in `b8c35a3d0`: 1 by options (c) and (d) together, 2 by "Details". See the addendum. Items 3 and 4 stay as they are.

1. **The grounding meter now draws.**
   - Base's `computeGrounding` got the stored `sources` as a Qt sequence (`Array.isArray` false) and returned null.
   - Live answers are made through the same `createObject` initial-property path (`Requester.qml:161-171`). So base most likely never drew the meter for any answer, and showed "Nothing backed this answer" instead.
   - Item 4 needs the sources read, so F copies them with `Array.from`. The meter that base meant to draw now draws wherever an answer has sources.
   - In the founder's thread, the agent's answer ("I do not know who this PC is for") now carries a red "Grounding 25% · guessing" chip and a meter bar with a knob, where base had the grey "Nothing backed this answer" (`shots/after-1920/founder-top-*.png`).
   - The 25% counts the agent source's 0.00 score as a real 0 retrieval match, which is the same score item 5 hides on the source row.
   - Options:
     - (a) Keep it: honest, and base's design.
     - (b) In `grounding.js`, drop a zero or absent score from the retrieval term, as item 5 does. The agent's answer would read about 38% "partial".
     - (c) Treat an answer whose sources are all unscored as "Nothing backed this answer", and draw no meter.
     - (d) Drop the meter and keep the chip.
   - I did not choose, because each changes what the founder sees on his own thread.
2. **"Asked the agent" is said twice on the agent's turn.** ToolRunner's stored bold "Asked the agent, you approved it before" sits right above the line "Asked the agent". `ToolRunner.qml` is mine for wording only, so I can trim either, but which one goes is a call for the lead.
3. **`ToolActivityRow.qml` still shows a raw `functionName` in monospace** on visible command results. I left it, to keep the scope; it could take the same readable sentences.
4. **"% full" left the status line.** `ContextMeter` already shows the fill, with the token counts in its tooltip.

## What I could not do, and what this does not prove

- **The live desktop is not verified.** Every run is in a nested KWin or Hyprland session.
- **The nested KWin's row-making stall.** In the nested KWin, a row the ListView asks for ahead of the view (its cache buffer, made asynchronously) is never made, on base as well. The test sets `cacheBuffer: 0` and scrolls the agent's turn into view; the probe says so. Rows in the real window are made as usual.
- **Pointer input in the test.** A pointer cannot be injected into the nested session headlessly, so the test's "click" calls the button's `click()`. The keys are real (`wtype`). In the screenshot pass, `open` sets the line's state.
- **The signed-out pill is not screenshotted.** It is checked in the test only.
- **The 239 ms bound.** The motion pattern accepts landings up to 239 ms while its label says 200 ms. The readings are 122-135 ms.
- **Translations.** I did not edit `translations/`. `test_translation_keys` fails until the lead adds the 18 keys listed above (20 before `b8c35a3d0`).
- **The scratch base tree's test copy.** The before run used the test as committed in `bee5e1374`, without the four checks `b4f658c52` added. The before for those four is `clip-before.out`.

## Addendum: the lead's two calls (`b8c35a3d0`)

One commit on top of `b4f658c52`. I amended it once before handing back, to sharpen one test check; it has never been pushed.

`git diff --stat 7751c1963..HEAD | tail -1` gives `12 files changed, 967 insertions(+), 170 deletions(-)`. The same 12 paths as before: none of the founder's nine, nothing under `translations/`, and `ToolRunner.qml` untouched.

### 1. Grounding: (c) and (d) together

Paths are under `dots/.config/quickshell/koompi/modules/koompi/aiChat/`.

- **`grounding.js:155-161`** adds `isScored(score)`: a score is scored when it is a finite number that does not round to 0.00. It is the same test item 5 used, and it now lives in one place.
- **`MessageSourceRow.qml:26`** uses `isScored`, so the row and the header cannot drift apart.
- **`MessageGroundingHeader.qml:28-30`**
  - The answer's grounding is computed over its scored sources only. An unscored source is still listed under the answer, but the sum does not count it.
  - If no source is scored, there is no chip. The answer carries the grey "Nothing backed this answer" when a lookup ran for it (unchanged rule, `backedNothing`), and nothing when none ran.
- **The meter is gone.** The "Calibration band" (track, fill and knob) and its `bandColor` are deleted (the file: +6, -56). Where scores exist, the chip remains ("Grounding N% - traced / not sure / guessing") with its tooltip. The file is 145 lines, down from 195.
- **`computeGrounding` itself is unchanged.**
  - `services/ai/TrustLedger.qml:35` and `services/ai/HallucinationReport.qml:23` call it directly, so their sums still count unscored sources.
  - So does the Feedback window's "Stated grounding" bar, which reads the ledger.
  - Changing them is behaviour, not drawing (the ledger feeds the trust report and its grounding floor), so I left it. If you want the ledger to match, the change is one line: filter with `isScored` at the top of `computeGrounding`. Say so and it is yours or mine.
- **Where the meter was referenced, and what I changed there:**
  - **Code:** only `MessageGroundingHeader.qml:152-194` as of `b4f658c52` (removed).
  - **Tests:** no test referred to it. `tests/test_assistant_plain_lines.sh` now checks that no answer's header draws anything under its row (`meters()`, expected 0).
  - **Manual:** `docs/manual/09-the-assistant.md` never described the meter. Its lines 27-28 now say the mark means the lookup "found nothing it could score", and that an answer whose sources carry a score says how well they back it, "such as \"Grounding 80% - traced\"".
  - **Design history:** `docs/brainstorm/sections/36-ai-failure-correction.html:19` ("Calibration band: a real meter, not a vibe") and `:230` ("KOOMPI's meter is grounding"). These are the brainstorm the meter came from, and I did not edit them. A line in the brainstorm or the blueprint saying the per-answer meter was dropped is the lead's call.
  - **Not the same surface:** `feedback/TrustRecoveryCard.qml` has its own `Meter` component. It draws two plain bars, with no knob, for "Stated grounding" and "Not corrected" across many turns, in the Feedback window. It is not drawn on an answer, so I left it. Say if "everywhere" included it.

### 2. "Details"

- **`ToolCallLine.qml:54-55`.** When the message already shows the call's fenced value, the line reads "Details". This covers `ask_agent` (task), `run_shell_command` (command) and `set_shell_config` (key = value), whose ToolRunner text leads with the action.
- The chevron, the raw call under it, the keys and the accessible description ("Show the call" / "Hide the call") are unchanged. The button's accessible name is the drawn text, so a screen reader hears "Details, button, Show the call".
- When the fence does not show the value, the line still says the full sentence ("Asked the agent: %1" and so on).
- `ToolRunner.qml` is unchanged.
- **"Details" is a new key.** `translations/en_US.json` has no "Details" entry, and no other QML uses the string.
- "Asked the agent", "Ran a command" and "Changed a setting" leave the list of new strings. They never had keys, so nothing is orphaned in `translations/`.
- `test_translation_keys` now lists 18 strings (`translation-keys-final.out`). The strings table above is updated.

### Checks (through `heavy.sh`)

Not the full suite, as you asked.

- **`tests/test_assistant_plain_lines.sh` on `b8c35a3d0`:** exit 0, 48 ok, 0 failures. File: `/home/userx/.tmp/F-handoff/addendum-plain-lines-2.out`, with its readings. The new and changed checks:
  - `lines`: "Details | Saved your name: Rithy".
  - Scrolled up, the answers carrying "Nothing backed this answer" are exactly "I do not know who this PC is for": the agent's answer, whose one source is unscored. No other row has the mark, and no "Grounding" chip is drawn (`grounding_up` 0).
  - At the newest message, the mark may sit only on that same answer.
    - The list can make it just above the view: it reads "I do not know who this PC is for" there, clipped out of sight.
    - My first run counted marks and failed for exactly this reason (`addendum-plain-lines.out`, 1 failure). So the check now names the marked answers instead of counting them. That is the amend.
  - The lookup thread now gives the other model's answer a scored source (0.82).
    - Its chip stays (`lookup_grounding` 1).
    - No answer's header draws anything under its row (`lookup_meters` 0).
    - The empty web lookup still has the mark (`lookup_backed` 1).
  - Motion is unchanged:
    - opening 132 ms and closing 123 ms, 8 frames;
    - pill 124 ms, 8 frames;
    - Reduce Motion 20, 12 and 5 ms with 0 frames between.
  - Network: 2 addresses, both 127.0.0.1.
- **What `b4f658c52` read on the same checks** (`readings-final.out`): the line was "Asked the agent | Saved your name: Rithy", and the scrolled-up mark count was 0, because the agent's answer had the red chip instead (see the 1920 shots in `shots/after-1920/founder-top-*.png`). I did not run the new `meters()` check against the old code, to save battery. The old header drew the band whenever grounding was non-null, which the old shots show.
- **`tests/test_assistant_window.sh` on `426016ec1`** (the same QML as `b8c35a3d0`; the amend changed only the test): exit 0, "assistant window: the full chat, its keys and its approval card, without the network". File: `addendum-assistant-window.out`.
- **Light checks:**
  - `test_file_length`: "ok: 1049 files under cap, 29 allow-listed and not grown".
  - `test_manual_references`: PASS.
  - `test_translation_keys`: fails on the 18 strings, as expected.

### Shots: the founder's thread at its top, 1920x1200

Files: `/home/userx/.tmp/F-handoff/shots-addendum/after-1920/founder-top-dark.png` and `founder-top-light.png`. The pass logs no QML errors.

- **The agent's turn:**
  - "KOOMPI AI · escalated agent";
  - bold "Asked the agent, you approved it before";
  - the task as a quoted line;
  - "↗ Details" with its chevron at the right.
- **The agent's answer:** "KOOMPI AI · escalated agent", then the grey "Nothing backed this answer" chip at the right of the header.
  - No percentage, no red, no bar and no knob.
  - Under it, "I do not know who this PC is for...", then Sources (1) with "AGENT" (no score) / Agent.
- **The other rows:** "Saved your name: Rithy" with its chevron. "KOOMPI AI · local" over the two later answers, which carry no mark.
- **The composer:** dot, laptop, "Gemma4 (E4B)", once. No pill.
- **"Scroll to Bottom"** shows because the view is at the top of the thread, as on base.
- **Dark and light** read the same. In light, the grey chip is the light palette's surface container.
