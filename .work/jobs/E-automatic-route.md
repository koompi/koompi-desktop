# E. Automatic: ChatGPT when online, this computer otherwise

Wave 2. Depends on D: your base contains it. Read D's report for the names it stored.
Design: `docs/design/bar-surfaces-2026-12.md`, section 7.3 and 8 (M4, M5).
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.

**You never sign in for real and never call OpenAI or any model.** The plan route is the `KOOMPI_CHATGPT_AUTH` stand-in plus recorded Responses streams served from `127.0.0.1`; the local route is a recorded stream too. `tests/test_ai_responses_wire.sh` and `tests/test_ai_e2e.sh` show how the existing tests do it.

## Goal

The founder: "For the Ask I would like to update the provider when online to use ChatGPT as the provider, authentication subscription."
One new model choice, Automatic, for the whole assistant (Ask and the Intelligence window share a thread and a model): the picked ChatGPT plan model when online and signed in, otherwise the model on this computer. It says where the next message will go before it is sent, and why when that is this computer.

## Owns

- new `services/ai/AutoRoute.qml`
- `services/ai/ModelRegistry.qml` (399 lines, capped at 403), `services/ai/Requester.qml` (393), `services/Ai.qml` (389): wiring only; the logic lives in `AutoRoute.qml`. If the wiring does not fit, move something whole out of the file into a new one and say what.
- `services/ai/request-errors.js`
- `modules/koompi/aiChat/composer/ModelPicker.qml`, `modules/koompi/aiChat/composer/ChatStatusBar.qml`
- `modules/settings/ai/ChatGptProvider.qml` (one switch)
- `docs/agents/ai.md`
- `tests/test_ai_model_picker.sh`
- new `tests/test_ai_auto_route.sh`

Not yours: `modules/koompi/island/**` (job B, running beside you). Ask reads `Ai.getModel()` and needs no change for the route. If Ask needs a change to show the fallback line, report the exact edit.

## Steps

1. **`AutoRoute.qml`.** Inputs: `Persistent.states.ai.model === "auto"`; `Network.linked && !Network.captivePortal` (not `Network.connected`: `services/Network.qml:49-55` says why); `ChatGptAccount.signedIn && ChatGptAccount.planUsage`; `Config.options.ai.planModel` resolving to a model in the registry; a hold. Outputs: `active`; `effectiveId` (the plan model's id, or the local model's); `onPlan`; `reason`, one of none, offline, signed out, no model picked, plan limit, unreachable, each with its `Translation.tr` line ("Offline", "Not signed in to ChatGPT", "No plan model picked", "Plan limit reached", "ChatGPT can't be reached").
2. **The registry answers with the effective model.** With `"auto"` stored, `currentModelId`, `getModel()` and `currentApiStrategy` follow `AutoRoute.effectiveId`. `setModel("auto")` stores `"auto"`; any other pick stores that pick, as today. `Ai` exposes what the views need (`Ai.autoRoute` or two properties).
3. **Decided at send.** The route is taken when `sendUserMessage` starts a request and held until that request and its tool turns end; going offline mid-answer does not switch the stream.
4. **Fallback, once.** In `Requester`, when the route is Automatic on the plan, no text has arrived for this turn, and the failure is "OpenAI unreachable" (`chatgpt_auth_5`, or the transport failing before a response) or the plan's limit (`usage_limit`, `usage_not_included` as `request-errors.js:98` reads them): send the same turn once to the local model and add one interface line, "Couldn't reach ChatGPT. Answered on this computer." or "Your ChatGPT plan's limit is used up for now. Answered on this computer." The user's message is not duplicated in the thread. A limit sets the hold until the reset the error names, or fifteen minutes; unreachable sets none (the next message tries again). `chatgpt_auth_3` and `chatgpt_auth_4` never fall back: they show their existing messages.
5. **Thread across routes.** The plan route is the `responses` format, the local one `openai`; tools are keyed by format (`services/Ai.qml:79`). A thread with a plan turn containing a tool call, then a local turn, then a plan turn, must send well-formed history each time. Fix what breaks inside your files; report what would need `Conversation.qml`.
6. **The picker.** `ModelPicker.qml`: Automatic is the first row, shown when a plan model is picked. Under its name: "Using ChatGPT plan" when the next message goes to the plan (OpenAI's guideline wording, already used in this file), or "On this computer" and the reason. Picking a model by hand leaves Automatic.
7. **The status line.** `ChatStatusBar.qml` shows the effective model as today. When what it says changes because the route changed, the text fades out and in on `Appearance.animation.elementMoveFast` (M4). Job F will later decide where the model's name is shown once; do not move it.
8. **The switch.** `ChatGptProvider.qml`, beside the picked model: "Use ChatGPT when online". On sets `Persistent.states.ai.model` to `"auto"`; off sets it to the local model. The first time a plan model is picked, it turns on. One line under it: "Questions, and the memory sent with them, go to OpenAI when you're online."
9. **Docs.** `docs/agents/ai.md`: the `"auto"` value, the inputs, the fallback and the hold.

## Acceptance

With the stand-in signed in and a plan model picked:

- Linked, no portal: a question goes to the plan route; the status line and Ask's label say ChatGPT; the picker's Automatic row says "Using ChatGPT plan".
- Not linked, or a captive portal: it goes to the local route; the row says "On this computer" and "Offline".
- Signed out: local, "Not signed in to ChatGPT". No plan model picked: Automatic is not offered.
- The link drops while an answer streams: the answer finishes or fails on the route it started on.
- The plan route is unreachable before any text: one local answer, one fallback line, one user message in the thread, and the stand-in's log shows the plan was tried once.
- The plan's limit: the same, and the next message goes local without trying the plan until the hold ends.
- `chatgpt_auth_4`: no fallback; the sign-in message shows.
- A hand-picked model is never rerouted.
- "Open in window" from Ask continues on the same effective model.
- A three-turn thread across routes with a tool call sends valid history each time (compare the recorded request bodies).
- An existing user (no `"auto"`, no plan model) sees no change at all: the picker, the status line and `/model` are as at base.
- The status line's text change fades; with Reduce Motion it takes 100 ms or less.
- `ModelRegistry.qml`, `Requester.qml` and `Ai.qml` are under their caps.
- Nothing left the machine: the test asserts every request went to `127.0.0.1`.

## Tests

- `tests/test_ai_auto_route.sh` (new): `AutoRoute`'s table of inputs to `effectiveId` and `reason`; the registry answering with the effective model; decided-at-send; the two fallbacks and the two non-fallbacks; the hold; the cross-route thread; the label's fade sampled per frame. Fails on base.
- `tests/test_ai_model_picker.sh`: the Automatic row, its two subtitles, and its absence with no plan model.

## Hand-off

- Screenshots: the picker with Automatic in both states; the status line on each route; the Settings switch; the fallback line in the window and in Ask. Dark and light, a Khmer string checked.
- The recorded request bodies of the cross-route thread.
- Whether Ask shows the fallback line as built, and the edit it needs if not.
- Confirmed-or-guess for each error code you keyed the fallback on.
- The paragraph for `docs/navigation.md` (the assistant's model).
