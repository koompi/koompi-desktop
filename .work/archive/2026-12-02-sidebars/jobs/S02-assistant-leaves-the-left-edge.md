# S02: The assistant leaves the left edge for the window

Design: `docs/design/sidebars-2026-12.md` sections 2.2 to 2.4, 3 (rows L1 to L4), 4.2 to 4.4, 5, 8 and 9. Read `/home/userx/workspace/koompi/koompi-desktop/.work/jobs/CONTRACT.md` first.
Wave 1. Depends on: nothing. Runs beside S01; the shared files are `docs/navigation.md` and `docs/manual/05-the-strip-along-the-top.md`, by section.

## Goal

The left sidebar is deleted: its window, pin, extend and detach, its IPC target, shortcuts, layer rule, corner and key. The chat it held is not cut. Its files move to `modules/koompi/aiChat/`, and the Intelligence window's Chat pane hosts that full chat in place of its own smaller one. The assistant then comes in two sizes on one thread: the island's Ask field (`Super+O`) and the Intelligence window (`Super+A`).

## Files owned

Under `dots/.config/quickshell/koompi/`:

- `modules/koompi/sidebarLeft/**`: two files deleted, 43 moved; the directory is gone at the end
- new `modules/koompi/aiChat/**` (the 43 moved files)
- `modules/koompi/intelligence/**`
- `modules/koompi/island/pages/ask/AskView.qml`, `ask.js` (a comment); `modules/koompi/island/pages/media/LyricsAsk.qml` (the import line only)
- `panelFamilies/KoompiFamily.qml`
- `modules/koompi/bar/LeftSidebarButton.qml` (renamed `AssistantButton.qml`, D2), `bar/BarContent.qml` (the lines that name the button), `verticalBar/VerticalBarContent.qml` (the same)
- `modules/koompi/screenCorners/ScreenCorners.qml`
- `modules/koompi/background/Background.qml` (line 196)
- `modules/koompi/tour/steps.js` (the step at lines 61-67)
- `services/Cliphist.qml` (line 30)
- `services/ai/TrustLedger.qml`, `services/ai/HallucinationReport.qml` (line 3 of each), `services/ai/ModelRegistry.qml` (the comment at 191)
- `welcome.qml` (the notice at line 178)
- `modules/common/Appearance.qml`: the four left-sidebar sizes at lines 378-381 only
- `modules/waffle/actionCenter/WaffleActionCenter.qml`: one `GlobalShortcut` added (D1). Nothing else under `modules/waffle/`.

Elsewhere:

- `dots/.config/hypr/hyprland/keybinds.lua` lines 47-52
- `dots/.config/hypr/hyprland/rules.lua` line 221
- `docs/navigation.md`: the Roles table and the paragraphs under it that name Now; the Entry points table and the Edges table; the `Super+A` and `Super+Alt+A` rows of the keyboard map; the Panel contract's table, its list of `LazySurface` surfaces and its pinned-panel paragraph; in "Decided for Phase 2, not yet built" the Now row, the "Assistant drawer" row and the `Super+Alt+A` sentence; and every sentence that says "both sidebars". Not the Today paragraph, not "The quick settings", not the `Super+Shift+Alt+,` row (S01), not the Workspaces section.
- `docs/manual/09-the-assistant.md`; `docs/manual/05-the-strip-along-the-top.md` ("The left end", lines 7-8); `docs/manual/01-coming-from-mac-or-windows.md` (line 59, "the sidebars")
- `tests/file-length-allow.txt` (the two `sidebarLeft/aiChat` rows)
- `tests/test_ai_model_picker.sh`, `test_ai_correction.sh`, `test_ai_settings_providers.sh`, `test_ai_control.sh`, `test_clipboard_watch.sh`, `test_easyeffects_login.sh`, `test_grab_binding.sh`, `test_island_ask.sh`, `test_keyboard_focus_gated.sh`, `test_lazy_surfaces.sh`, `test_memd_on_demand.sh`, `test_motion.sh`, `test_panel_press_passthrough.sh`, `test_pinned_panel_focus.sh`, `test_screen_corners.sh`, `tests/qml/tst_press_passthrough.qml`
- new `tests/test_assistant_window.sh`

Not yours: `GlobalStates.qml` (`sidebarLeftOpen` stays: the waffle action center is built on it), `modules/common/Config.qml` (no key goes; `sidebar.ai.textFadeIn` keeps its path), `modules/koompi/sidebarRight/**`, `modules/koompi/controlCenter/**`, `modules/settings/**`, `services/Ai.qml` and the rest of `services/ai/**`, `modules/koompi/island/Island.qml`, `hypr/hyprland/keybinds_island.lua`, `keybinds_shell_extra.lua`, `README.md`, `translations/*.json`.

## Evidence (at `1f060ace9`)

- `sidebarLeft/SidebarLeftContent.qml:16-18`: one tab, the chat. Line 97: the placeholder for an empty sidebar.
- `sidebarLeft/SidebarLeft.qml` (314 lines): window, pin, extend, detach; lines 25-34 call `MemoryService.load()` and `Ai.refreshLitertLmModels()` on every open; IPC `sidebarLeft` at 262-276; shortcuts `sidebarLeftToggle`, `sidebarLeftOpen`, `sidebarLeftClose`, `sidebarLeftToggleDetach` at 278-312.
- The chat is 43 files: 38 under `sidebarLeft/aiChat/` (with `activity/`, `approval/`, `composer/`, `feedback/`, `memory/`) and `AiChat.qml`, `ApiCommandButton.qml`, `ApiInputBoxIndicator.qml`, `DescriptionBox.qml`, `ScrollToBottomButton.qml` in `sidebarLeft/`. 7,461 lines.
- Importers outside the directory: `intelligence/ChatPane.qml:6-7`, `ActivityPane.qml:5-6`, `MemoryPane.qml:2`, `ModelChip.qml:5`, `ActiveContextPane.qml:6`; `island/pages/ask/AskView.qml:10`; `island/pages/media/LyricsAsk.qml:7`; `panelFamilies/KoompiFamily.qml:24-26`; and by relative path `services/ai/TrustLedger.qml:3` and `services/ai/HallucinationReport.qml:3` (`"../../modules/koompi/sidebarLeft/aiChat/grounding.js"`).
- Inside the chat, six files import the bare `qs.modules.koompi.sidebarLeft` for the four helpers: `aiChat/ChatComposer.qml:6`, `ChatTranscript.qml:5`, `RecallStrip.qml:4`, `composer/ChatStatusBar.qml:5`, `composer/AttachMenu.qml:4`, `composer/CommandPalette.qml:3`.
- The window's own chat: `intelligence/ChatPane.qml` (183 lines) has a list of `AiMessage`, an `ApprovalCard` loader under each (97-107), a plain `StyledTextArea` and a send button (129-181). It has no slash commands, attachments, status line or recall strip. `AiChat.qml` (223 lines) wires `ChatTranscript`, `ChatComposer`, `ChatCommands`, `CommandCompletion`, `ContextMeter`, `RecallStrip`, `KeyboardHelpSheet`, `AttachMenu` and `ModelPicker`. Approvals in the full chat are drawn by `aiChat/MessageCodeBlock.qml:27-44`.
- `intelligence/IntelligenceContent.qml:157`: `ModelChip {}`. Lines 159-183: the "Back to the sidebar" button. `intelligence/Intelligence.qml:44-52`: the open handler, which calls `MemoryService.load()` and not `Ai.refreshLitertLmModels()`.
- `IntelligenceContext.chatScrollY` (`IntelligenceContext.qml:22`) is written by `ChatPane.qml:25-32` and `ThreadsPane.qml:44`.
- Readers of `GlobalStates.sidebarLeftOpen` in the koompi family: `bar/LeftSidebarButton.qml:34,37,44,51`; `screenCorners/ScreenCorners.qml:13-14`; `services/Cliphist.qml:30`; `background/Background.qml:196`; `tour/steps.js:66`; `intelligence/IntelligenceContent.qml:167`; `island/pages/ask/AskView.qml:255`; `aiChat/AnnotationSourceButton.qml:26`, `SearchQueryButton.qml:29`, `MessageSourceRow.qml:61`, `MessageTextBlock.qml:183` (each closes the sidebar when it opens a link) and `composer/ChatStatusBar.qml:103` (probes the local server only while the sidebar is open).
- The waffle family uses the same flag and the `sidebarLeftToggle` shortcut for its action center: `modules/waffle/actionCenter/WaffleActionCenter.qml:17-111`. Lines 103-111 are the `islandToggle` alias N01 added so `Super+M` keeps working there.
- `island/pages/ask/AskView.qml:250-258`: the "Open in sidebar" button sets `sidebarLeftOpen` and closes the island.
- `hypr/hyprland/keybinds.lua:47-52`: `SUPER + A` to `sidebarLeftToggle`, `SUPER + ALT + A` to `sidebarLeftToggleDetach`, a two-line comment, `SUPER + SHIFT + I` to `intelligenceToggle`. The file is at its row in `tests/file-length-allow.txt` and may only shrink.
- `hypr/hyprland/rules.lua:221`: the `quickshell:sidebarLeft` layer rule.
- `screenCorners/ScreenCorners.qml:12-17`: the four corner actions. Lines 114-145: scrolling in a left corner changes brightness, in a right corner the volume (`sidebar.cornerOpen.valueScroll`).
- `bar/BarContent.qml:147-163` lays the bar out around `leftSidebarButton` and already handles it being hidden.
- `tour/Tour.qml:31-39`: a step's `demo` is a `GlobalStates` flag the tour sets true while the step shows.

## Do

Four commits at least, in this order. The shell loads after each.

### 1. Move the chat (paths and imports only)

- `git mv modules/koompi/sidebarLeft/aiChat modules/koompi/aiChat`, then `git mv` the five files `AiChat.qml`, `ApiCommandButton.qml`, `ApiInputBoxIndicator.qml`, `DescriptionBox.qml`, `ScrollToBottomButton.qml` from `sidebarLeft/` into `modules/koompi/aiChat/`.
- Every `qs.modules.koompi.sidebarLeft.aiChat` becomes `qs.modules.koompi.aiChat` (with `.activity`, `.approval`, `.composer`, `.feedback`, `.memory` as before), in the chat, the Intelligence window, the island, `KoompiFamily.qml` and the tests.
- The bare `import qs.modules.koompi.sidebarLeft`: in a file now in `aiChat/` itself it is dropped (same directory); in a file under `aiChat/composer/` it becomes `import qs.modules.koompi.aiChat`.
- `services/ai/TrustLedger.qml:3` and `HallucinationReport.qml:3`: the relative path to `grounding.js`.
- `tests/file-length-allow.txt`: the rows for `AiMessage.qml` and `memory/MemoryBrowser.qml` take the new paths; keep the file `LC_ALL=C` sorted.
- Tests that only name a path or an import (`test_ai_model_picker.sh:13-19,130`, `test_ai_correction.sh:19`, `test_ai_settings_providers.sh:98`, `test_ai_control.sh:67`, `test_keyboard_focus_gated.sh:18-20`, `test_motion.sh:187`) follow in this commit.
- `SidebarLeft.qml` and `SidebarLeftContent.qml` still exist after this commit and import the chat from its new place. The left sidebar still works. Run the suite here; it must match the baseline before you go on.

### 2. The window hosts the full chat

- `intelligence/ChatPane.qml` becomes a thin host: one `AiChat`, centred, as wide as `Math.min(920, width)`, filling the height. Its own list, composer, `send()`, follow timer and approval loader go. The composer has the cursor when the pane is shown, on the window's open and on a switch back to the Chat pane.
- Check by test and by eye that these work in the window: typing a line and `Enter`; a slash command (`/help` opens the sheet); `/model` alone opens the picker; `Escape` closes an open sheet first, then (with none open) closes the window through `IntelligenceContent`'s handler; `PageUp` and `PageDown` scroll the transcript while `Ctrl+PageUp` and `Ctrl+PageDown` still change pane; a pending command's approval card shows and its buttons answer (`MessageCodeBlock`).
- `IntelligenceContext.chatScrollY`: if the full chat keeps its own place when you leave the Chat pane and come back, remove the property and its two writers; if it does not, keep the behaviour by the smallest change inside `aiChat/ChatTranscript.qml` and say which you did.
- Delete `intelligence/ModelChip.qml` and its use at `IntelligenceContent.qml:157`: the chat's status line has the picker.
- Delete the "Back to the sidebar" button (`IntelligenceContent.qml:159-183`).
- `intelligence/Intelligence.qml`: the open handler also calls `Ai.refreshLitertLmModels()`, every open, for the reason `SidebarLeft.qml:30-31` gives. Carry that one-line reason over.
- The header comments of `Intelligence.qml` and `ChatPane.qml` describe the sidebar as the other surface. Rewrite or delete them.

### 3. Delete the left sidebar and repoint what named it

- Delete `sidebarLeft/SidebarLeft.qml` and `SidebarLeftContent.qml`; the directory is now empty and gone. In `KoompiFamily.qml` remove the import at line 24 and the loader at line 60. The koompi family no longer has the IPC target `sidebarLeft` or any `sidebarLeft*` shortcut.
- The chat's five readers of `sidebarLeftOpen` use `intelligenceOpen`: the four link openers close the window, and `ChatStatusBar.qml:103` probes while the window is open. Fix the comment above it (96-97).
- `services/Cliphist.qml:30`: `intelligenceOpen` in place of `sidebarLeftOpen` (the composer reads the newest entry on `Ctrl+V`).
- `background/Background.qml:196`: drop the left term; the right panel's stays.
- `island/pages/ask/AskView.qml:250-258`: the button reads `Translation.tr("Open in window")`, a fitting symbol (`open_in_full`), sets `GlobalStates.intelligenceOpen = true` and closes the island. It must land on the Chat pane: set `IntelligenceContext.currentPane = 0` first, or call what the `intelligence` IPC's `pane` does. `ask.js:3` and `:68`: reword the comments that say "sidebar".
- `services/ai/ModelRegistry.qml:191`: the comment says "when the sidebar opens".
- `welcome.qml:178`: step 1 of the notice says "Open the left sidebar with Super+A". Reword it for the assistant window, keeping one `Translation.tr` string; report the old and the new string.
- `tour/steps.js:61-67`: the step becomes the assistant. Title and body in the tour's plain voice: `Super` and `A` opens the assistant; `Super` and `O` asks a quick question under the bar, and `Tab` there translates. `keys: ["Super", "A"]`, `demo: ""`: the window covers the whole screen and takes the keyboard, so the tour cannot show it and stay usable. If a demo of the island's Ask page is possible through an existing flag without touching `Island.qml`, use it and say so; otherwise none.

### 4. Entry points

- (D1) `keybinds.lua`: `SUPER + A` dispatches `quickshell:intelligenceToggle` with `description = "Shell: Toggle the assistant"`. Delete the `SUPER + ALT + A` line, the `SUPER + SHIFT + I` bind and its comment. The file gets shorter; do not touch its allow-list row.
- (D1) `modules/waffle/actionCenter/WaffleActionCenter.qml`: add a `GlobalShortcut` named `intelligenceToggle` that calls `root.toggleOpen()`, next to the `islandToggle` alias and with the same kind of one-line reason. This keeps `Super+A` opening the action center in the waffle family, which has no Intelligence window.
- `rules.lua`: delete line 221.
- (D2) `git mv bar/LeftSidebarButton.qml bar/AssistantButton.qml`. `toggled` and `onPressed` use `intelligenceOpen`. The answer dot shows when a response finishes while neither the window nor the island is open, and clears when the window opens. Rename the id and the two comments in `BarContent.qml:147-163` and the use at `verticalBar/VerticalBarContent.qml:67`. Layout, size and colours do not change; `tests/test_bar_contrast.sh` and `test_bar_wiring.sh` must pass untouched.
- `screenCorners/ScreenCorners.qml`: a left corner opens nothing. Remove the two left entries from `actionForCorner` and make the push and the press do nothing there. A left corner keeps its region, and hosts it, only while `sidebar.cornerOpen.valueScroll` is on, because scrolling there still changes brightness; with `valueScroll` off a left corner hosts no hot corner at all. The right corners do not change.

### 5. Docs

- `docs/navigation.md`:
  - Roles: five roles, not six. Remove the Now row and the "One role is named for where it is going" paragraph. Fix every "six" that counts roles, including in "The tour is a utility surface".
  - Add one short paragraph: the assistant is a utility surface in two sizes, the island's Ask and the Intelligence window, on one thread; what the window's Chat pane holds; its key and IPC target (`intelligence`: `toggle`, `open`, `close`, `pane <name>`).
  - Entry points: replace the Left sidebar row with an Assistant window row (key `Super+A`, the star, no corner, no gesture, IPC yes). Edges: the left edge opens nothing; say what the left corner still does.
  - Keyboard map: `Super+A` is the assistant window; the `Super+Alt+A` row goes.
  - Panel contract: remove the Left sidebar row; "both sidebars" in the `LazySurface` list becomes the right panel; the pinned-panel paragraph loses the left sidebar, `Ctrl+P`, `Super+A` as its toggle, and the sentence about the detached sidebar. Add the Intelligence window to the conformance table as it is: no grab (it covers the screen), `Exclusive` while `intelligenceOpen`.
  - "Decided for Phase 2, not yet built": remove the Now row, the "Assistant drawer" row and the `Super+Alt+A` sentence. "The six roles stay six" follows the new count.
- `docs/manual/09-the-assistant.md`, "Where it is": `Super+A` opens the assistant as a window over the desktop, or click the KOOMPI star; `Super+A` or `Escape` puts it away; `Super+O` asks a quick question under the bar without leaving your work. Remove the `Super+Shift+I` and `Super+Alt+A` lines. Read the rest of the page and fix anything that says panel or sidebar.
- `docs/manual/05-the-strip-along-the-top.md` lines 7-8: the star opens the assistant.
- `docs/manual/01-coming-from-mac-or-windows.md:59`: "the sidebars" in the list of Settings pages.

## Deletes

- `sidebarLeft/SidebarLeft.qml` (314 lines), `sidebarLeft/SidebarLeftContent.qml` (102), `intelligence/ModelChip.qml` (99)
- about 150 lines of `intelligence/ChatPane.qml` and 27 of `IntelligenceContent.qml`
- the koompi family's IPC target `sidebarLeft`; shortcuts `sidebarLeftToggle`, `sidebarLeftOpen`, `sidebarLeftClose`, `sidebarLeftToggleDetach`
- binds `SUPER + ALT + A` and `SUPER + SHIFT + I` (D1); the layer rule for `quickshell:sidebarLeft`
- the top-left and bottom-left corner actions
- the left sidebar's pin, extend and detach, with their in-panel keys `Ctrl+P`, `Ctrl+O`, `Ctrl+D`
- `Appearance.sizes.sidebarWidth`, `sidebarWidthFraction`, `sidebarWidthExtended` and `sidebarWidthExtendedFraction` (`modules/common/Appearance.qml:378-381`): their only reader is `SidebarLeft.qml:121-127`. Grep the whole tree, waffle included, and remove the ones nothing reads. `sidebarWidthRight` stays.
- no config key; no migration.

Moved: 43 files to `modules/koompi/aiChat/`; `bar/LeftSidebarButton.qml` to `bar/AssistantButton.qml`.

Strings added: "Open in window", the reworded welcome notice, the tour step's title and body (the tour's strings are plain JS; check how `steps.js` is translated before you assume). Strings whose last use you delete: the design doc's section 8 has the list a script produced; check it against your diff and report the real list.

## Tests to add (fail on `dev` first)

`tests/test_assistant_window.sh`. Static part, no compositor:

- `modules/koompi/sidebarLeft` does not exist; `modules/koompi/aiChat/AiChat.qml` does;
- no file under `dots/.config/quickshell/koompi` outside `modules/waffle/` and `GlobalStates.qml` names `sidebarLeft` or `SidebarLeft`;
- `keybinds.lua` binds `SUPER + A` to `quickshell:intelligenceToggle`, and nothing under `dots/.config/hypr` names `sidebarLeft` or binds `SUPER + SHIFT + I` or `SUPER + ALT + A` (D1);
- `intelligence/ChatPane.qml` contains `AiChat` and no `StyledTextArea`; `intelligence/ModelChip.qml` does not exist;
- `AskView.qml` sets `intelligenceOpen` and not `sidebarLeftOpen`.

Nested part (Hyprland in headless KWin, the way `tests/test_control_center.sh` does it, private bus, no model and no network):

- `ipc intelligence open` shows the window, and the item with active focus is the chat's composer;
- typing `/help` and `Enter` shows the keyboard help sheet; `Escape` closes the sheet and the window stays open; `Escape` again closes the window;
- `/model` and `Enter` shows the model picker; `Escape` closes it and the composer has the focus again;
- with the window open on another pane, the island's "Open in window" path (call what the button calls) lands on the Chat pane;
- the real key: `SUPER + A` through `wtype` toggles `intelligenceOpen` (as `test_bar_keys.sh` or `test_control_center.sh` sends keys);
- a push into the top-left corner changes no open flag, and the top-right corner still toggles the right panel (this may live in `test_screen_corners.sh` instead; do not assert it twice).

Update, keeping what each proved:

- `test_lazy_surfaces.sh`: remove the left sidebar from the probe shell (lines 34, 49) and its row (112). The Intelligence window is not a `LazySurface` and reports no `built`; do not add it.
- `test_grab_binding.sh`: remove the left sidebar from the probe and from the three surface lists (206, 265, 300) and the `click_out` at 234. The right panel, Search, the cheatsheet, the Launchpad and the island still cover the grab.
- `test_pinned_panel_focus.sh`: the left half goes with the left sidebar's pin; the right panel's half stays whole.
- `test_panel_press_passthrough.sh:11` and `tests/qml/tst_press_passthrough.qml:4`: the right panel only.
- `test_screen_corners.sh`: the left corner opens nothing, and with `valueScroll` off hosts no hot corner; the right corner's assertions do not change. The probe must not name `sidebarLeftOpen`.
- `test_clipboard_watch.sh:108,170`: `intelligenceOpen` in place of `sidebarLeftOpen`, same assertion.
- `test_memd_on_demand.sh:86-90`: the left sidebar's run goes; the Intelligence run at 92-95 already proves the daemon starts on open. Line 31 uses `sidebarLeft close` only to ask whether the shell is up: use `sidebarRight close`.
- `test_easyeffects_login.sh:199-234`: the same, five times.
- `test_ai_model_picker.sh`: the `CHIP` assertions at 20 and 87-89 go with `ModelChip.qml`; replace them with one that the window's Chat pane reaches the same picker through `AiChat.qml`. Everything it proves about `ChatComposer`, `ChatStatusBar`, `ModelPicker`, `ChatCommands` and `AiChat.qml` stays, at the new paths.
- `test_island_ask.sh:25-27`: the checks for the translator tab under `sidebarLeft/` become one check that the directory is gone; add that the Ask button names the window.

## Acceptance (the lead re-runs these)

- `tests/test_assistant_window.sh` passes, and fails on the base commit.
- Every test in "Update" passes, and so do `test_island_ask.sh`, `test_island_shell.sh`, `test_ai_threads.sh`, `test_ai_control.sh`, `test_ai_correction.sh`, `test_ai_settings_providers.sh`, `test_bar_wiring.sh`, `test_bar_contrast.sh`, `test_bar_keys.sh`, `test_file_length.sh`, `test_motion.sh`, `test_keyboard_focus_gated.sh`, `test_translation_keys.sh` (it fails only on the strings you added; name them).
- This finds nothing:
  `grep -rnE 'sidebarLeft|SidebarLeft|LeftSidebarButton|leftSidebarButton|ModelChip|intelligenceToggle.*SHIFT' dots/.config tests docs | grep -vE 'modules[./]waffle[./]|GlobalStates\.qml|docs/design/|docs/brainstorm/|tests/test_assistant_window\.sh'`
- `grep -rn 'left sidebar\|left-hand panel\|Super+Alt+A\|Super+Shift+I' docs/navigation.md docs/manual` finds nothing.
- `find dots/.config/quickshell/koompi/modules/koompi/aiChat -type f | wc -l` prints 43, and `git log --follow --oneline -2 -- dots/.config/quickshell/koompi/modules/koompi/aiChat/AiMessage.qml` shows history from before the move.
- `git diff --stat <base>..HEAD -- dots/.config/hypr/hyprland/keybinds.lua` shows only deletions and one changed line.
- In a nested session: `Super+A` opens the window with the cursor in the composer; the shell log has no `is not a type`, `is not installed`, `TypeError`, `ReferenceError` or `Binding loop`; `hyprctl configerrors` inside the nested session is empty.
- With the panel family switched to waffle in a nested session (`Ctrl+Super+P` cycles it), `Super+A` still opens its action center (D1). Say how you checked.
- Full suite: no failure that is not in the baseline.

## Screenshots

`hyprshot.sh <worktree> /tmp/S02-hypr 1920x1200`, dark and light; say the real output size:

- `window-chat-empty`: `ipc:intelligence open` on a new thread. The starter prompts and the composer sit in one centred column; nothing stretches across the screen; one model picker on screen, in the status line, none in the title bar.
- `window-chat-thread`: with a few messages (use `/test`, the markdown test message, so no model is called). Code blocks fit the column; the transcript scrolls.
- `window-help`: after `/help`. The help sheet reads well at this width.
- `window-model-picker`: after `/model`. The picker opens above the composer, inside the column.
- `window-attach`: the attach menu open.
- `window-khmer`: the shell in Khmer, Chat pane. Placeholder and status line do not clip.
- `ask-open-in-window`: `ipc:island pageWith ask x` with an answer shown or the buttons visible; the last button reads "Open in window".
- `bar-left`: the bar's left end, at rest and with the answer dot (D2).
- `tour-assistant`: the tour on the assistant step.
- `before-sidebar`: the left sidebar on the base commit, for the report's before and after.

`shellshot.sh ... 1366x768`: `window-chat-empty` and `window-model-picker` fit.

## Out of scope

Cutting anything from the chat itself: slash commands, the status line, attachments, the recall strip, the feedback and memory windows all stay as they are. Restyling the Intelligence window or its other four panes. A docked or side-by-side assistant (D6). Renaming `sidebar.ai.textFadeIn`. The waffle family beyond the one alias. `GlobalStates.sidebarLeftOpen`. The right panel (S01). The README.
