# N07: Ask and Translate pages; the sidebar's translator tab removed

Design: `docs/design/island-2026-11.md` sections 4.4, 4.7 (Ask, Translate), 8, and the Ask and Translate rows of 6 and 7. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` and `docs/agents/ai.md` first.
Wave 3. Depends on: N01 merged. Runs beside N06; the one shared file is `docs/navigation.md`, by section.

## Goal

`Super+O` opens a one-line field in the island. Enter asks the assistant and the answer grows the island. `Tab` turns the field into a two-pane translator. The left sidebar's translator tab, its config keys and its Settings switch are deleted.

## Files owned

Under `dots/.config/quickshell/koompi/`:

- new `modules/koompi/island/pages/AskPage.qml` and `pages/ask/**` (the answer view, the translate view, a translate runner)
- delete `modules/koompi/sidebarLeft/Translator.qml` and `sidebarLeft/translator/**`
- `modules/koompi/sidebarLeft/SidebarLeftContent.qml`: the tab list
- `modules/koompi/bar/LeftSidebarButton.qml`: the translator condition
- `modules/settings/interface/SidebarsSection.qml`: the "Enable translator" switch
- `modules/common/Config.qml`: remove the `sidebar.translator` block
- `modules/koompi/tour/steps.js`: the left-panel step only

Elsewhere:

- new `dots/.config/hypr/hyprland/keybinds_island.lua`, and its `require` in `dots/.config/hypr/hyprland.lua` after `keybinds_shell_extra` (`keybinds.lua` may not grow)
- `docs/navigation.md`: the Now role paragraph, the left sidebar's Entry points row, the Search sentence that says "the left sidebar's `trans -brief` call", and the island's Ask row in the Keyboard map. Not the Workspaces section, not the media rows (N06).
- `docs/manual/09-the-assistant.md`
- new `tests/test_island_ask.sh`

Not yours: `services/Ai.qml` and `services/ai/**` (use them, do not change them; if Ask cannot be built without a change there, stop and report the exact need), `sidebarLeft/aiChat/**`, `sidebarLeft/SidebarLeft.qml` (detach stays), `services/launcherSearch/Translator.qml` (Search's `translate` keeps working), `modules/koompi/screenTranslator/**`, `IslandOptions.qml`.

## Lead's corrections (2026-11-30, read these first; they override the text below)

- **Moved into wave 2.** You run beside N03 (peek), N04 (Day and Timer, right panel) and N05 (Rust lyrics), on a base with N01 merged. Two files are shared by section: `modules/koompi/tour/steps.js` (N04 owns the right-panel step, you the left-panel step) and `docs/navigation.md` (N04 owns the right panel, bar popups and `Super+Alt+C/D/T` rows; you own the rows listed above). Touch only your lines; the lead merges both.
- Where this file says "the wave-2 tree", read the base commit you were given.
- Read the contract's section "The island as N01 built it". The page root is `pages/AskPage.qml` with parts in `pages/ask/`. The registry already lists `ask`; an `available: false` page (for `policies.ai` 0) is skipped by the row and refused by `page ask`.
- The attached island is filled with the bar's colour (`colBarBackground`, commit `45c0e4a66`). Design the page for that surface: no grey card inside it.
- `Super+O` is bound nowhere today.
- `.work/tools/kwinshot.py` now reads QImage format 16; you do not need a scratch copy.

## Evidence (at `6e2a427cd`)

- `services/Ai.qml`: `sendUserMessage(message)`, `cancelRequest()`, `newThread()`, `messageIDs`, `messageByID`, signals `tokenStreamed` and `responseFinished`, `currentModelId`, `models`. `Requester.sendUserMessage` queues, cools down and compacts by itself.
- `Config.options.policies.ai`: 0 no, 1 yes, 2 local only.
- `sidebarLeft/Translator.qml` (251 lines) runs `trans` with `language.translator.{engine,sourceLanguage,targetLanguage}` after a 300 ms typing delay (`sidebar.translator.delay`), so text leaves the machine while it is being typed. `sidebar.translator.enable` is false by default.
- `services/launcherSearch/Translator.qml` builds the same `trans -brief -no-bidi` argv for Search and says the row is online.
- `SidebarLeftContent.qml:15-19`: the tab list is AI when `policies.ai` is not 0, plus Translator when enabled. `LeftSidebarButton.qml:19` reads the same key.

## Do

1. **Ask** (`pages/AskPage.qml`, parts in `pages/ask/`).
   - A field 48 px high: a leading icon, the text field with a placeholder, a button that switches to Translate. `initialFocusItem` is the field.
   - Enter sends through `Ai.sendUserMessage`. While waiting: `ThinkingIndicator` (it already stops under Reduce Motion). The answer renders as text under the question, growing the page to a cap of about 420 px, then scrolling. `Escape` during a request cancels it first; a second `Escape` closes.
   - It is the assistant's current thread and model. The footer always shows the model's name and where it runs: "On this computer" for a local endpoint, else the provider's name. Buttons: Copy, New chat (`Ai.newThread()`), Open in sidebar (opens `sidebarLeftOpen` on the same thread and closes the island).
   - A tool call that needs approval is not approved here: show "The assistant wants to do something that needs your approval" with the Open in sidebar button, and leave the approval card to the sidebar.
   - `policies.ai` 0: `available` is false, the page and its dot do not exist, `Super+O` does nothing. No model or no key: one line saying so and a button to Settings. Never switch model, never retry on another provider.
2. **Translate**, the field's other face (`Tab` in the field, or the button; `Tab` again returns).
   - Two panes side by side, source left and result right, each with its language above it (reuse the language list `trans -list-all` gives; move what is useful from `sidebarLeft/translator/`). A swap button. A character count on the source.
   - Enter translates; `Shift+Enter` is a new line. Nothing is sent while typing. The footer says "Online: <engine>" before the first request, from `language.translator.engine`.
   - Copy on the result. A failure says "Could not translate. Check the connection." beside the result and keeps the source text.
   - One `trans` process per request; a new request stops the old one.
3. **Key.** `keybinds_island.lua`: `SUPER + O` to `hl.dsp.global("quickshell:islandAsk")`, description `"Shell: Island - ask"`. It is required after `keybinds.lua`, so `hl.bind` is already the wrapper that arms the Super-release interrupt; say so in the file's first comment as `keybinds_ai.lua` does.
4. **Remove the sidebar tab.** `Translator.qml`, `translator/`, the tab entry and its component in `SidebarLeftContent.qml`, the condition in `LeftSidebarButton.qml` (the button now shows when `policies.ai` is not 0), the Settings switch, the `sidebar.translator` block in `Config.qml` (this shrinks the allow-listed file; lower nothing by hand, the test reads the real count).
5. **Stale config.** A user who had `sidebar.translator.enable: true` keeps the key in `config.json`. Read `docs/agents/migrations.md` and `koompi-migrate`'s merge: if an unknown key is inert, say so in the report with the evidence; if it warns, breaks the load or is rewritten on every save in a way that matters, write a migration that drops it.
6. **Docs.** `docs/navigation.md`: the Now role holds the assistant only; the left sidebar row loses "or translator"; the Search sentence names `language.translator` without the sidebar; the Keyboard map gains `Super+O`. `tour/steps.js`: the left-panel step. Manual page 09: the translator section now describes the island.

## Deletes

- `sidebarLeft/Translator.qml`, `sidebarLeft/translator/` (3 files, about 380 lines)
- config keys `sidebar.translator.enable`, `sidebar.translator.delay`
- the "Enable translator" switch in Settings
- no keybind (the tab had none)

## Tests to add (fail on `dev` first)

`tests/test_island_ask.sh`, headless. The network stays shimmed: the AI endpoint is the local fixture server the existing AI tests use (`tests/test_ai_e2e.sh` shows the shape), and `trans` is a PATH shim that records its argv and prints a canned line.

- `ipc island page ask`: the field has focus; typing "hi" and Enter makes exactly one request to the fixture, and the answer text appears; the footer names the fixture's model;
- `Escape` during a slow fixture answer cancels the request and leaves the island open;
- `policies.ai` 0: `ipc island page ask` leaves the island shut;
- Translate: typing does not run the `trans` shim; Enter runs it once with the source text and the configured languages; the result pane shows the canned line; a second Enter while the first is running leaves one process;
- the `trans` shim exiting non-zero shows the failure line and keeps the source text;
- static: no `Translator.qml` under `sidebarLeft`, no `sidebar.translator` in `Config.qml` or Settings, `SUPER + O` bound once, `keybinds.lua` not longer than its row.

## Acceptance (the lead re-runs these)

- `test_island_ask.sh` passes and fails on the wave-2 tree; `test_island_shell.sh`, `test_ai_e2e.sh`, `test_ai_remote_default.sh`, `test_keyboard_focus_gated.sh`, `test_file_length.sh`, `test_motion.sh`, `test_bar_wiring.sh` pass; the Search translate test (find it by `grep -l 'translate' tests/*.sh`) passes.
- `grep -rn 'sidebar.translator\|sidebarLeft.translator\|translatorEnabled' dots tests docs | grep -v docs/design/` finds nothing.
- `Config.qml` is shorter than 827 lines.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/N07-hypr 1920x1200`, dark and light, against the fixtures:

- `ask-empty`: the one-line field, placeholder, nothing else;
- `ask-answer`: a four-line answer; the question, the answer, the footer naming the model and where it runs, the three buttons;
- `ask-long`: an answer past the cap; the island stops growing and the text scrolls;
- `ask-no-model`: the line and the Settings button;
- `translate`: both panes, the languages, the count, the online line;
- `translate-khmer`: Khmer source and result; no clipping, sensible wrapping;
- `sidebar-left`: `ipc:sidebarLeft open`; one assistant, no tab bar left behind with a single tab.

`shellshot.sh ... 1366x768`: `translate` fits; the panes stack if they must.

## Out of scope

Approving tools in the island. Model picking in the island. Quick math and currency (Search has the calculator). Removing the sidebar's detach. On-device translation.
