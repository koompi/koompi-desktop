# D. ChatGPT sign-in ends with a model

Wave 1. Depends on nothing. E is built on what you store.
Design: `docs/design/bar-surfaces-2026-12.md`, section 7.1 and 7.2.
Paths are under `dots/.config/quickshell/koompi/` unless they start with `tests/` or `docs/`.

**You never sign in for real and never call OpenAI.** Everything runs against the fake server in `tests/test_ai_chatgpt_auth.sh` and the `KOOMPI_CHATGPT_AUTH` stand-in helper in `tests/test_ai_settings_providers.sh`. The founder does the real sign-in after deploy.

## Goal

Today a user signs in with ChatGPT and nothing happens: a plan model has to be typed by id (`modules/settings/ai/ChatGptProvider.qml:161`). After this job, signing in lists the plan's models, the user picks one, and it is ready in the chat's model list. No model id is hard-coded anywhere.

## Owns

- `scripts/ai/chatgpt_auth.py`
- `services/ChatGptAccount.qml`
- `modules/settings/ai/ChatGptProvider.qml`, `modules/settings/ai/endpoint-form.js`
- `modules/common/Config.qml`: one key, `ai.planModel` (string, default empty)
- `modules/common/Persistent.qml`: one flag for "the first-sign-in note was shown"
- `docs/agents/ai.md`
- `tests/test_ai_chatgpt_auth.sh`, `tests/test_ai_settings_providers.sh`

## Steps

1. **Re-read the public pages yourself** (a plain fetch, no account, nothing of the founder's in the request): `developers.openai.com/siwc/token-sharing-open-source/models-and-inference` and `developers.openai.com/siwc/ui-ux-guidelines`. The design doc's section 7.1 was read through a summariser. Build on what the pages say; where they differ from 7.1, follow the pages and say so.
2. **`chatgpt_auth.py models`.** A new command: `GET <api>/models` with the bearer `token` would print, where `<api>` is `RESOURCE` (`https://api.openai.com/v1`) or the override `KOOMPI_CHATGPT_API` for tests. Keep entries whose `visibility` is `"list"`. Print one JSON array of `{"slug": ..., "name": ...}` (`name` from `display_name`, falling back to the slug) and nothing else; never the token. Exits as `token` does: 3 no plan scope, 4 sign in again, 5 unreachable, 1 otherwise. A body that is not the expected shape is exit 1 with one line on stderr, not a crash. The existing host check (`checked_url`) applies to the override.
3. **`ChatGptAccount`.** `models` (the list), `modelsKnown`, `modelsProblem` (plain words, from the exit code, reusing `problemFor` where it fits), `refreshModels()`. Refresh after a successful sign-in, and when the signed-in account changes; clear on sign-out. `manageUsageUrl` becomes `https://chatgpt.com/settings/usage` and the TODO above it goes.
4. **Settings.** In `ChatGptProvider.qml`, signed in with plan usage: a list of the plan's models by name, one picked. Picking writes `Config.options.ai.planModel` (the slug) and makes sure `ai.extraModels` has the matching plan entry (`Form.planEntry`, now taking the name too) and no plan entry the list no longer offers. States, each with one line of plain words: loading; the list; the list could not be read (the typed id field stays here as the fallback, with "Try again"); signed in without plan usage (as today). The page refreshes the list when it opens.
5. **The note.** The first time a sign-in succeeds, and only then, one short notice in the page: questions you send with a ChatGPT model use your ChatGPT plan and go to OpenAI; this is separate from anything KOOMPI. One button, "OK". Persist that it was shown.
6. **Docs.** `docs/agents/ai.md`: the `models` command and its exits, `ai.planModel`, what is confirmed and what is a guess.

## Acceptance

- With the fake server: sign in, and the list shows the server's listed models by display name; a model whose `visibility` is not `"list"` is absent.
- Pick one: `ai.planModel` holds its slug, `ai.extraModels` holds one plan entry for it, and the chat's model list (`/model`) offers it with "Using ChatGPT plan".
- Pick another: one plan entry, the new one. A hand-added non-plan `extraModels` entry is untouched.
- The list fails (the server answers 500, then is down): the page says why, offers "Try again" and the typed id.
- Sign out: the list is gone; `ai.planModel` and its entry stay (signing in again needs no second pick).
- "Manage usage" is shown while signed in and opens the URL through the test's `xdg-open` stand-in.
- The note shows once across two sign-ins.
- `status` and `models` print no token; `grep` the test's captured output for the fake token.
- No request in any test goes anywhere but `127.0.0.1` (assert it in the test: the fake server's log is the whole of the traffic, and the helper runs with a `no_proxy`/unroutable guard as the existing test does).
- An existing user with no `ai.planModel` key and a typed plan entry keeps working; say what they see.

## Tests

- `tests/test_ai_chatgpt_auth.sh`: the fake server gains `/models`; cases for the list, the visibility filter, a malformed body, 401 (exit 4), no plan scope (exit 3), unreachable (exit 5), and no token in the output. Fails on base (`models` is not a command).
- `tests/test_ai_settings_providers.sh`: the stand-in helper gains `models`; pick, re-pick, list failure and fallback, the note once, Manage usage. Fails on base.

## Hand-off

- A table: each thing built on OpenAI's behaviour, marked confirmed (page or `chatgpt_auth.py` line) or guess. At least: the endpoint, the `models` array, `slug`, `display_name`, `visibility`, paging, the error statuses.
- Screenshots of the Settings page in each state, dark and light, with a Khmer string checked.
- The names E will read: the config key, `ChatGptAccount`'s properties, the shape of the plan entry.
- What the founder should watch for at the real sign-in.
