# F. The assistant window says less

Wave 3. Depends on E: your base contains D and E. It started early, beside B: `aiChat/ThinkingIndicator.qml` is B's (one optional colour property) until B lands; do not edit it.
Design: `docs/design/bar-surfaces-2026-12.md`, section 10, items 2 and 3.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.
The evidence is the live screenshot the lead holds (`assistant.png`); ask for its path in your dispatch prompt and read it.

## Goal

The Intelligence window shows its plumbing to someone who asked a question. Three changes, nothing else:

1. The model's name is on screen once at rest.
2. A tool call reads as one plain line; the raw call is there on demand.
3. Marks that mean nothing are not shown: "Nothing backed this answer" on a greeting, a score of 0.00, a code block headed "None".

No model, route, memory, approval or tool behaviour changes. This job changes what is drawn.

## Owns

- `modules/koompi/aiChat/**`
- `modules/koompi/intelligence/**`
- `services/ai/ToolRunner.qml`: the wording of the lines it adds to the thread, nothing else (it is on the file-length allow-list and may only shrink)
- `docs/manual/09-the-assistant.md`
- `tests/test_assistant_window.sh`, `tests/test_ai_correction.sh`, only where one asserts a line that changes
- new `tests/test_assistant_plain_lines.sh`

`aiChat/AiMessage.qml` is on the allow-list at 577 lines: it may only shrink. Move a block out whole if you need room.

## Steps

1. **The name, once.** Today it shows in the status pill at the top of the chat (`aiChat/composer/ChatStatusBar.qml:165`, as the raw model code, and in the screenshot it overlaps the first message), in the header of every answer ("KOOMPI AI · local · Gemma4 (E4B)"), and on the composer's button (`aiChat/ChatComposer.qml:329`). Keep the composer's button as the one place at rest, with the readable name, the reachable-or-not dot, and under or beside it the route line E built ("Using ChatGPT plan" / "On this computer"; OpenAI's guideline asks for it near the composer or the model selector). The status pill shows only when there is something to act on (not reachable, needs a key, needs sign-in, a request running with Stop) and never over a message. An answer's header names the model only when it differs from the current one. Keep E's fade on the route line.
2. **Tool calls.** A line like `called set_owner_name {"name": "..."}` becomes one sentence in plain words per tool, through `Translation.tr`, with the important value in it ("Saved your name: Rithy"). A tool with no sentence of its own gets "Used <tool's readable name>". The raw name and arguments open on a click or a key on the line, closed by default. Approval cards are not touched.
3. **The agent task block.** A one-line task shown as a code block headed "None" with line numbers: draw it as a quoted line. Keep the code block for real code, and give a block with no language no header label.
4. **"Nothing backed this answer".** Read `aiChat/grounding.js` and `MessageGroundingHeader.qml` first. Show the mark only on an answer for which a lookup ran (memory, files, the web, the agent) and returned nothing that backs it. An answer for which no lookup ran, a greeting for one, carries no mark. If the data on a message cannot tell those two apart, stop and report what is missing rather than guess from the text.
5. **Scores.** A source row's "AGENT · 0.00": hide a score that is zero or absent; keep the source's kind.
6. `docs/manual/09-the-assistant.md`: where the model's name is, and how to see a tool call's detail.

## Acceptance

- The founder's thread from the screenshot, rebuilt as a fixture (`aiChat/testMessage.js` shows how messages are faked): the model's name appears once; no pill overlaps a message; the two tool lines are sentences; the task is a quoted line; the greeting has no mark; no "0.00".
- The raw call is reachable by pointer and by keyboard, and announced by its role.
- With the model unreachable, needing a key, or needing sign-in, the status pill shows with its action, as at base.
- An answer from a model other than the current one still names it.
- A lookup that ran and backed nothing still shows the mark; a correction ("This is wrong") still works (`test_ai_correction.sh`).
- Slash commands, attachments, the picker, approvals and Ask are unchanged; "Open in window" still lands on the thread.
- `AiMessage.qml` and `ToolRunner.qml` are no longer than at your base.
- Dark and light, and a Khmer string in each new sentence checked for wrapping.

## Tests

- `tests/test_assistant_plain_lines.sh` (new): the fixture thread rendered headless; assert the visible text of each row (no `called `, no `{"`, no "None" header, no "0.00", the model's name counted once), the mark's two cases, and that the detail opens. Fails on base.
- No test reaches a model or the network.

## Hand-off

- Before and after screenshots of the fixture thread at 1920x1200 and at the nested session's real size, dark and light.
- The table of tools and their sentences; the tools left on the generic line.
- The rule you used for the mark, in one sentence, and the fields it reads.
- `Translation.tr` strings added and orphaned.
