# S02 report: the assistant leaves the left edge for the window

Branch `worktree-agent-ab06597a26e083c67`, base `d67eb3eb9`, final commit `95ede2d85`.

```
 95 files changed, 642 insertions(+), 989 deletions(-)
```

Decisions taken as the lead set them: D1 (Super+A toggles the Intelligence window; Super+Shift+I and Super+Alt+A go; the waffle action center gets an `intelligenceToggle` alias), D2 (the star stays and opens the window, renamed `AssistantButton.qml`), D6 (no docked assistant).

## Commits

| commit | what |
|---|---|
| `f8abc117f` | 1. The chat moves to `modules/koompi/aiChat` (paths and imports only). Suite run alone on it: matches the baseline. |
| `4ca41a56a` | 2. The window's Chat pane is the full chat; ModelChip and "Back to the sidebar" go; the open handler refreshes the local models. |
| `1980e027a` | 3. The left sidebar goes; everything that named it names the window. |
| `af82adb43` | 4. Entry points: Super+A and the star open the window, the left edge opens nothing, waffle alias. |
| `481d1ccc3` | Fix: the right hot corner fired nothing (see "A bug the move exposed"); the window test reaches the window. |
| `f70d405b3` | Fix: a rebuilt Chat pane holds the place it was left at; the window test's picker and readings. |
| `95ede2d85` | Fix: the refilling model's repeated count signal no longer lets the held place go. |

## What changed and why (at HEAD)

### 1. The move (f8abc117f)

- `git mv modules/koompi/sidebarLeft/aiChat modules/koompi/aiChat`, plus `AiChat.qml`, `ApiCommandButton.qml`, `ApiInputBoxIndicator.qml`, `DescriptionBox.qml` and `ScrollToBottomButton.qml` out of `sidebarLeft/`. That is 43 files; `git diff -M` shows 44 renames with `bar/LeftSidebarButton.qml -> bar/AssistantButton.qml` (R088).
- Imports follow: `qs.modules.koompi.sidebarLeft.aiChat[.x]` -> `qs.modules.koompi.aiChat[.x]` in the chat, the window panes (`ActiveContextPane.qml`, `ActivityPane.qml`, `MemoryPane.qml`), `island/pages/ask/AskView.qml:10`, `island/pages/media/LyricsAsk.qml:7`, `panelFamilies/KoompiFamily.qml:24-25`. The bare `import qs.modules.koompi.sidebarLeft` is dropped in files now in `aiChat/` (`ChatComposer.qml`, `ChatTranscript.qml`, `RecallStrip.qml`) and becomes `import qs.modules.koompi.aiChat` under `aiChat/composer/` (`AttachMenu.qml:4`, `ChatStatusBar.qml:5`, `CommandPalette.qml:3`).
- `services/ai/TrustLedger.qml:3`, `services/ai/HallucinationReport.qml:3`: the relative path to `grounding.js`.
- `tests/file-length-allow.txt`: the `AiMessage.qml` and `memory/MemoryBrowser.qml` rows take the new paths, `LC_ALL=C` sorted.
- The path-only tests followed in the same commit (`test_ai_model_picker.sh`, `test_ai_correction.sh`, `test_ai_settings_providers.sh`, `test_ai_control.sh`, `test_keyboard_focus_gated.sh`, `test_motion.sh`, `tests/qml/tst_press_passthrough.qml`).
- The left sidebar still loaded on this commit; a hyprshot of it (`move-shot.out`) and the full suite were run before anything else changed: `235 passed, 2 skipped, 3 failed`, the same three as the baseline (`suite-c1.log`).

### 2. The window hosts the full chat (4ca41a56a, and f70d405b3 and 95ede2d85 for the place)

- `intelligence/ChatPane.qml` (24 lines, was 183): one `AiChat`, centred, `width: Math.min(920, root.width)` (the base pane's own 920, with its reason kept as the header comment), full height. `Component.onCompleted` gives the chat focus (`chat.forceActiveFocus()`, which `AiChat.onFocusChanged` hands to the composer) and passes the saved place; `Component.onDestruction` saves it. Its own list, text area, `send()`, follow timer and approval loader are gone.
- `IntelligenceContext.chatScrollY` is **kept**: the pane's `Loader` destroys the Chat pane on every pane switch and on close, so the full chat does not keep its own place. The behaviour lives in `aiChat/ChatTranscript.qml`:
  - `:20-23` `resumeY` (the place to hold) and `place` (-1 at the end, else `contentY`), read and written by `ChatPane.qml:11,14`.
  - `:48-58` `settle()`: hold the place if there is one, else follow the newest message.
  - `:161-189` the list calls `settle()` through `Qt.callLater` from both `onCountChanged` and `onContentHeightChanged`, so a burst of changes runs it once, after the burst. Only a count that differs from the filled one is a new message and lets the place go (`:168`); the first fill of a rebuilt list is not one. A `Connections` on `contentY` lets it go when anything else moves the view (the wheel in `StyledListView` sets `contentY` without a movement signal; a Connections block because an `onContentYChanged` on the instance would replace StyledListView's own handler).
  - Why it took three tries, each found in the nested test. (1) Resuming once from `onCountChanged` and leaving `onContentHeightChanged` following the end: `kept 0 28`; an empty list counts as at its end, so the height changes of the first fill queued `positionViewAtEnd` after the resume. (2) Holding the place until the user moves or a message arrives (f70d405b3): `kept 968 1256`. A console trace of the rebuild (`dbg1/test_assistant_window.log`) showed why: the `ScriptModel` sends `countChanged` three times at count 3 while it fills, the third after `ChatPane` handed over the place, and the handler took it for a new message. (3) 95ede2d85: only a changed count is a new message.
- `intelligence/IntelligenceContent.qml`: `ModelChip {}` (was :157) and the "Back to the sidebar" button (was :159-183) deleted; `intelligence/ModelChip.qml` deleted.
- `intelligence/Intelligence.qml:48-50`: the open handler calls `Ai.refreshLitertLmModels()` every open, with SidebarLeft's reason carried over. `:11` header comment rewritten (the sidebar is no longer the other surface). `:14` `readonly property var window: panel` (the PanelWindow's id became `panel`): a `Scope`'s `children` cannot be counted or walked from QML ("List doesn't define a Count function"), so the window test reaches the window the way `Island` exposes `window`.
- `aiChat/AiChat.qml:16`: `readonly property ChatTranscript transcriptItem` so the pane can pass the place without the transcript and the composer naming each other.
- `aiChat/ChatComposer.qml:190`: Tab moves to the transcript only without Ctrl, so `Ctrl+Tab` reaches `IntelligenceContent`'s pane switch. The sidebar's "Open the full window" button (`open_in_full`, was :363-371) is gone: inside the window it would open the window.

### 3. The left sidebar goes (1980e027a)

- Deleted `sidebarLeft/SidebarLeft.qml` (314) and `sidebarLeft/SidebarLeftContent.qml` (103); the directory is gone. `KoompiFamily.qml`: the import and the loader (was :60). The koompi family has no `sidebarLeft` IPC target and no `sidebarLeft*` shortcut.
- The chat's readers of `sidebarLeftOpen` read `intelligenceOpen`: the link openers close the window (`AnnotationSourceButton.qml:26`, `MessageSourceRow.qml:61`, `MessageTextBlock.qml:183`, `SearchQueryButton.qml:29`); `composer/ChatStatusBar.qml:103` probes while the window is open, comment at :96-97 fixed.
- `services/Cliphist.qml:30`, `background/Background.qml:196`: as the job says.
- `island/pages/ask/AskView.qml:252-256`: "Open in window", `open_in_full`, calls `IntelligenceContext.openChat()` (`IntelligenceContext.qml:26-31`: place -1, pane 0, open), then closes the island as before. `ask.js:3,68` comments reworded.
- `services/ai/ModelRegistry.qml:191`, `aiChat/composer/AttachMenu.qml:26`, `aiChat/composer/ModelPicker.qml:9,121`, `ChatComposer.qml:262`: comments that said sidebar.
- `welcome.qml:178`: one string, "Open the left sidebar with Super+A" -> "Open the assistant with Super+A" (full strings below).
- `tour/steps.js:61-67`: icon `auto_awesome`, title "The assistant", body in the tour's voice (Super and A or the star opens it over the desktop, Escape puts it away; Super and O for a quick question, Tab there translates), `keys: ["Super", "A"]`, `demo: ""`. No island demo: a tour demo can only set a `GlobalStates` flag, and `GlobalStates.islandOpen` opens the island on whatever page it shows; the Ask page is reached through the `islandPageRequested` signal (`GlobalStates.qml:50`), which a flag cannot send without touching `Island.qml` or `Tour.qml`.
- `modules/common/Appearance.qml:376`: `sidebarWidth`, `sidebarWidthFraction`, `sidebarWidthExtended`, `sidebarWidthExtendedFraction` removed after a whole-tree grep (waffle included) found no reader left; `sidebarWidthRight` stays, its comment reworded.

### 4. Entry points (af82adb43, 481d1ccc3)

- (D1) `hypr/hyprland/keybinds.lua:47`: `SUPER + A` -> `quickshell:intelligenceToggle`, "Shell: Toggle the assistant". The `SUPER + ALT + A` line, the `SUPER + SHIFT + I` bind and its comment are gone (`1 insertion(+), 6 deletions(-)`). `rules.lua`: the `quickshell:sidebarLeft` layer rule (was :221) deleted.
- (D1) `modules/waffle/actionCenter/WaffleActionCenter.qml:88-94`: `GlobalShortcut { name: "intelligenceToggle" }` -> `root.toggleOpen()`, with a one-line reason, next to the `islandToggle` alias. Each family loads its own (`KoompiFamily.qml:40` Intelligence, `WaffleFamily.qml:30` the action center), so the name is never registered twice.
- (D2) `bar/LeftSidebarButton.qml` -> `bar/AssistantButton.qml`: `toggled` and `onPressed` use `intelligenceOpen` (:34,37); the answer dot shows when a response finishes while neither the window nor the island is open (:43-44) and clears when the window opens (:51). `BarContent.qml:116,147-163` and `verticalBar/VerticalBarContent.qml:49,67`: the id and comments. Layout, size and colours unchanged.
- `screenCorners/ScreenCorners.qml`: the two left entries of `actionForCorner` are gone (was :13-14); a corner hosts a region only if it has an action or `sidebar.cornerOpen.valueScroll` is on (:186-188).

### A bug the move exposed (481d1ccc3)

`ScreenCorners.qml` called the action as `screenCorners.actionForCorner[corner]?.()` in my af82adb43 version (so a left corner with no action would do nothing). In this Qt that expression **never calls the action and reports no error**: `test_screen_corners.sh` showed the right corner no longer opening the right panel. `:17-22` `fire(corner)` looks the action up and calls it if there is one; both call sites (`:115`, `:118`) use it. With it the test passes again. Worth knowing for the gotchas note: optional call `?.()` on a property-held arrow function is silently a no-op here.

### 5. Docs

- `docs/navigation.md`: five roles; the Now row and its paragraph gone; every "six" that counted roles fixed, including "The tour is a utility surface"; one paragraph on the assistant as a utility surface in two sizes on one thread, its Chat pane, `Super+A`, IPC `intelligence` (`toggle`, `open`, `close`, `pane <name>`); Entry points: an Assistant window row (Super+A, the star, no corner, no gesture, IPC yes); Edges: the left edge opens nothing, the left corner still changes brightness by scrolling when `valueScroll` is on; Keyboard map: `Super+A` is the window, `Super+Alt+A` gone; Panel contract: no Left sidebar row, the right panel in the `LazySurface` list, the pinned-panel paragraph without the left sidebar, `Ctrl+P` or the detached sidebar; the Intelligence window in the conformance table (no grab, `Exclusive` while `intelligenceOpen`); "Decided for Phase 2": Now row, Assistant drawer row and the `Super+Alt+A` sentence gone; "The six roles stay six" follows the count. Beyond the job's list: the island paragraph's "closes neither side panel" became "does not close the right panel", since there is one side panel left.
- `docs/manual/09-the-assistant.md` "Where it is": Super+A or the star; Super+A or Escape puts it away; Super+O for a quick question. The Super+Shift+I and Super+Alt+A lines gone; nothing else on the page said panel or sidebar.
- `docs/manual/05-the-strip-along-the-top.md:7-8`: the star opens the assistant. (S01 shares this file by section; I touched only those lines.)
- `docs/manual/01-coming-from-mac-or-windows.md:59`: "the sidebars" in the Settings list. `docs/manual/README.md`: its one-line summary of chapter 09 said sidebar.

## Deleted files

- `dots/.config/quickshell/koompi/modules/koompi/sidebarLeft/SidebarLeft.qml` (314 lines)
- `dots/.config/quickshell/koompi/modules/koompi/sidebarLeft/SidebarLeftContent.qml` (103)
- `dots/.config/quickshell/koompi/modules/koompi/intelligence/ModelChip.qml` (99)

`git diff --stat d67eb3eb9..HEAD | tail -1`: `95 files changed, 642 insertions(+), 989 deletions(-)`

Acceptance greps at HEAD:

```
$ grep -rnE 'sidebarLeft|SidebarLeft|LeftSidebarButton|leftSidebarButton|ModelChip|intelligenceToggle.*SHIFT' dots/.config tests docs | grep -vE 'modules[./]waffle[./]|GlobalStates\.qml|docs/design/|docs/brainstorm/|tests/test_assistant_window\.sh'
(nothing, rc=1)
$ grep -rn 'left sidebar\|left-hand panel\|Super+Alt+A\|Super+Shift+I' docs/navigation.md docs/manual
(nothing, rc=1)
$ find dots/.config/quickshell/koompi/modules/koompi/aiChat -type f | wc -l
43
$ git log --follow --oneline -2 -- dots/.config/quickshell/koompi/modules/koompi/aiChat/AiMessage.qml
f8abc117f assistant: the chat moves out of the left sidebar to modules/koompi/aiChat
c756296c9 feat(ai): a correction is decided by the call record, not by what the model claims
$ git diff --stat d67eb3eb9..HEAD -- dots/.config/hypr/hyprland/keybinds.lua | tail -1
 1 file changed, 1 insertion(+), 6 deletions(-)
```

Line balance (`git diff --numstat -M`): outside tests and docs 72 files, +155 -825; tests +463 -134 (the new test is 345 lines); docs +24 -30.

## Moved files

43 files `modules/koompi/sidebarLeft/aiChat/**` and `sidebarLeft/{AiChat,ApiCommandButton,ApiInputBoxIndicator,DescriptionBox,ScrollToBottomButton}.qml` -> `modules/koompi/aiChat/`; `bar/LeftSidebarButton.qml` -> `bar/AssistantButton.qml`. Files changed beyond imports after the move: `AiChat.qml` (R098), `ChatComposer.qml` (R096), `ChatTranscript.qml` (R080), the four link openers, `ChatStatusBar.qml`, `AttachMenu.qml`, `ModelPicker.qml`, all as listed above.

## The test that fails without the change

`tests/test_assistant_window.sh` (new). Static part: the move, the pane, the deletes, the binds, the star, the waffle alias, the island hand-over. Nested part (Hyprland in headless KWin 1366x768, private bus, fixture model on 127.0.0.1 with a `curl` shim that lets only the fixture's port through, no network): the chord is registered, config errors, the dispatcher opens on Chat with the composer focused, `/help` lists commands, PageUp, Ctrl+PageUp/Down, the place is kept across a pane switch and a close, Ctrl+Tab, F1 and Escape order, `/model` and Escape, the island hand-over, and the approval card (Risk 3) drawn once inside the chat's own `AiMessage` in `ChatPane`, its Reject button clicked, the card gone and the turn going on to the fixture.

Before, on `d67eb3eb9` (`aw-static-on-base.log`), rc=1 with 15 failures:

```
FAIL: modules/koompi/aiChat/AiChat.qml does not exist
FAIL: the window's Chat pane does not host AiChat
FAIL: the window's Chat pane still has its own text area
FAIL: intelligence/ModelChip.qml still exists
FAIL: the window's title bar still has a model chip
FAIL: opening the window does not refresh the local models
FAIL: modules/koompi/sidebarLeft still exists
FAIL: outside the waffle family, still naming the left sidebar: dots/.config/quickshell/koompi/panelFamilies/KoompiFamily.qml
  ... and 34 more paths, one per line (Cliphist.qml, AskView.qml, ScreenCorners.qml, LeftSidebarButton.qml, steps.js, ModelChip.qml, the window panes, every file under sidebarLeft/ ...)
FAIL: SUPER + A is not bound once to quickshell:intelligenceToggle with its description: 'hl.bind("SUPER + A", hl.dsp.global("quickshell:sidebarLeftToggle"), { description = "Shell: Toggle left sidebar" })'
FAIL: the Hyprland config still has: dots/.config/hypr/hyprland/keybinds.lua:47:hl.bind("SUPER + A", hl.dsp.global("quickshell:sidebarLeftToggle"), { description = "Shell: Toggle left sidebar" })
dots/.config/hypr/hyprland/keybinds.lua:48:hl.bind("SUPER + ALT + A", hl.dsp.global("quickshell:sidebarLeftToggleDetach"), { description = "Shell: Detach left sidebar" })
dots/.config/hypr/hyprland/keybinds.lua:51:hl.bind("SUPER + SHIFT + I", hl.dsp.global("quickshell:intelligenceToggle"),
dots/.config/hypr/hyprland/rules.lua:221:hl.layer_rule({ match = { namespace = "quickshell:sidebarLeft" }, animation = "slide left"})
grep: dots/.config/quickshell/koompi/modules/koompi/bar/AssistantButton.qml: No such file or directory
FAIL: the bar's star does not toggle the window
FAIL: the waffle family has no intelligenceToggle, so Super+A opens nothing there
FAIL: the island's Ask does not hand over to the window
FAIL: the island's Ask still opens the left sidebar
FAIL: IntelligenceContext.openChat() does not open the window
rc=1
```

After, on `95ede2d85`, from a clean clone of the branch (`final-aw/test_assistant_window.log`, 33 s):

```
ok   static: the Chat pane is AiChat; no own text area, no model chip, no left sidebar; Super+A, the star and Ask open the window; waffle keeps Super+A
ok   setup: the fixture model is the assistant's model
ok   Hyprland registers Super+A as "Shell: Toggle the assistant"
ok   the nested Hyprland with keybinds.lua loaded reports no config errors
note: Super+A typed through wtype left the window at 'false 0'
ok   Super+A's dispatcher opens the window on Chat with the cursor in the composer
ok   /help and Enter list the commands in the transcript
ok   PageUp scrolls the transcript
ok   Ctrl+PageDown still changes pane
ok   Ctrl+PageUp back to Chat: the composer has the cursor
ok   back on Chat, the transcript is where it was left
ok   Ctrl+Tab in the composer changes pane
ok   F1 shows the keys sheet
ok   Escape closes the sheet and the window stays
ok   Escape again closes the window
ok   reopened, the composer has the cursor and the transcript is where it was left
ok   /model alone opens the picker
ok   Escape closes the picker and the composer has the cursor again
note: a second wtype keyboard while the picker was open left picker and window at 'false true 0'
ok   setup: the window is on the Memory pane
ok   the island's hand-over lands on Chat at the newest message, the cursor in the composer
ok   setup: a message waits for a decision
ok   the approval card is drawn once, inside the chat's own messages
ok   the card's Reject button is there
ok   Reject answers the card: it goes and the turn goes on to the model
ok   Super+A's dispatcher closes the window again
ok   assistant window: the full chat, its keys and its approval card, without the network
rc=0
```

Two readings are notes, not checks:
- `wtype_super_a`: Super+A typed with wtype leaves the window closed. wtype's keys never reach compositor binds in the nested Hyprland, so the test drives the bind's own dispatcher (`hl.dsp.global("quickshell:intelligenceToggle")`) and separately checks that `SUPER + A` is registered with that dispatcher and description.
- `picker_blip`: `false true 0`. With the picker open, one more `wtype` (a bare Shift) closed it and left the window open on Chat. Each `wtype` run adds a virtual keyboard; the window loses keyboard focus for that moment and `ModelPicker.qml:124` (unchanged, the chat's own) dismisses on focus loss. That is why `/model` and its Escape go through one `wtype` call in the test. A real keyboard does not come and go, so this is a test-harness effect, not a user-facing one; it is recorded so nobody re-learns it.

## Full suite

After, on `95ede2d85`, from a clean clone of the branch (`suite-final.log`):

```
235 passed, 2 skipped, 4 failed
skipped: test_hypridle_logged.sh test_search_bench_parity.sh
failed: test_audiod_no_socket.sh test_file_length.sh test_shell_services.sh test_translation_keys.sh
```

Against the baseline for `d67eb3eb9` (235 passed, 2 skipped, 3 failed):
- There is one test more, 241 against 240: `test_assistant_window.sh`, which passes. `test_screen_corners.sh` passes too.
- `test_audiod_no_socket.sh` and `test_shell_services.sh` fail with "audiod does not build", as on base.
- `test_file_length.sh` reports one line only, the base failure: "dots/.local/share/koompi/libexec/update grew from 688 to 701 lines". No file of this branch, and no moved `aiChat` path, is reported.
- **`test_translation_keys.sh` is new: it passes on base and fails here.** Its message is "2 Translation.tr literal(s) have no key in en_US.json", for "Open in window" and the reworded welcome notice. Those are the two strings this branch adds (see "Translation strings"). I may not edit `translations/*.json`, so I left it. Running `manage-translations.sh update` would clear it.

The suite log has four `FAIL:` lines: the two audiod builds, `update grew`, and the two translation keys.

## Screenshots

The shots are in `/home/userx/.tmp/S02-handoff/shots/` (`dark/`, `light/`, `1366x768/`, `before-*.png`). Sizes, checked with `file`: 22 shots are 1920x1200, `before-*` and `tour-assistant` among them, taken by `hyprshot.sh` at 1920x1200. The four `bar-left*` files are 640x72 crops of the bar's left end, cut from that output with `grim -g`. The three 1366x768 shots are 1366x768: two from `hyprshot.sh` at that size, and one from `shellshot.sh` (KWin). Every session except the `before-*` pair ran the scratch tree at the branch, and every session that opened the chat had the loopback fixture model. The fixture logged its request count per session: 0 in dark2, small and kwin; 2 in light (the island question and "Answer slowly please"). In the shell logs of the light, small and KWin sessions, `is not a type|is not installed|TypeError|ReferenceError|Binding loop` matched 0 lines. dark2 had two TypeErrors, neither in a file this branch touches. The first is the waffle sliders with no audio service. The second, `GroupButton.qml:114`, calls `altAction()` without a check on press-and-hold. The first attach click in dark2 was taken as a press-and-hold, so it raised that error and opened nothing. The light session's click opened the menu.

What I looked at, and what I saw:

- `window-chat-empty` (dark, light; 1366x768 in Hyprland and in KWin): the starter prompts and the composer sit in one centred column, and nothing stretches across the screen. The title bar has no model chip. The status line reads `fixture-llm` with the reachable dot. **Two ways into the model picker are on screen**: the status line, and the composer row's "Fixture Model" indicator (`ChatComposer.qml:326-332`, the chat's own, unchanged from base). See "Not done".
- `window-chat-thread` (dark, light): two `/test` messages and the `/help` list. The table and the C++ code block fit the 920 column, and the transcript scrolls. The status pill floats over the top of the list, as it did in the sidebar.
- `window-help` (dark, light): what `/help` gives in the chat, the command list in the transcript, ending "Press F1 for the keys." `window-help-keys` (dark, light): the F1 sheet. It reads well at this width, and the transcript stays above it.
- `window-model-picker` (dark, light, 1366x768): the picker opens above the composer, inside the column, with the fixture model ticked. At 1366x768 on an empty thread, the open picker leaves too little height and the starter prompts sit over the empty-state description. This is the chat's own layout and was not checked on base. At 1920x1200 there is room.
- `window-attach` (light): the attach menu (Selection, This window, Screenshot, File...) open above the composer, inside the column, with the button tooltip showing. The dark2 attempt hit the press-and-hold path above and is not kept.
- `window-khmer` (dark, light): the window, panes, title, placeholder and starters in Khmer. Nothing clips: the composer placeholder, the status line and the pane names all fit. In light the thread is the one the island asked into, which shows the hand-over keeps one thread.
- `ask-open-in-window` (dark, light): the island's Ask with the fixture's answer. Its buttons read Copy, New chat, Open in window, with Open in window last and its `open_in_full` symbol.
- `bar-left`, `bar-left-dot`, `desktop-dot` (dark, light): the star at rest, then the star with the answer dot after an answer finished while the window and island were shut. Size and colours are as before.
- `waffle-super-a` (dark): in the waffle family, `quickshell:intelligenceToggle` (the Super+A dispatcher) opens the waffle action center. `hyprctl configerrors` printed nothing in that session.
- `before-sidebar.png`, `before-window.png`: the base commit's left sidebar and window, for before and after.
- `tour-assistant` (dark, light): the tour's step 8/17, "The assistant", reading "Press Super and A, or click the KOOMPI star, and the assistant opens over your desktop... Escape puts it away", with the Super + A keys. The text matches `steps.js` at HEAD.
  - These came from their own session (`shots.sh tour`, log `shots-tour3.log`): 24 shots, one per click on Next. Only these two are kept.
  - Why one per click: how many clicks it takes to reach a step varies from run to run. The search, overview and right-panel steps can each spend a click closing the surface they opened.
  - The launchpad step's surface covers Next, so after each click the launchpad was shut through its IPC. That call does nothing on the other steps.
  - Dark reached 8/17 on click 10 and light on click 9. The session opened no chat and started no fixture.
  - In its shell log the error pattern above matched 0 lines.

## Translation strings

Added (2):
- "Open in window" (`AskView.qml:253`)
- the welcome notice, reworded (`welcome.qml:178`): old "Language not listed or incomplete translations?\nYou can choose to generate translations for it with Gemini.\n1. Open the left sidebar with Super+A, set model to Gemini (if it isn't already)\n2. Type /key, hit Enter and follow the instructions\n3. Type /key YOUR_API_KEY\n4. Type the locale of your language below and press Generate"; new: the same with "1. Open the assistant with Super+A, ...".

`test_translation_keys.sh` fails on exactly these two.

The tour step's title and body are plain JS in `steps.js`, translated at `Tour.qml:163,176` as `Translation.tr(root.step?.title)`; no translation JSON holds any tour step today, so the new "The assistant" and its body and the old "What your work is doing" and its body are keys nobody has.

Orphaned (16, from a script over every `Translation.tr("...")` literal at base and HEAD): "Ask anything. Enter sends, Shift+Enter starts a line.", "Back to the sidebar", "Enjoy your empty sidebar...", the old welcome notice, "Nothing asked yet", "Open in sidebar", "Open the full window", "Send (Enter)", "Stop and free the model's slot", "Stop the answer", "Switch model", "This machine answers on its own. Ask it something, or open Threads to pick up where you left off.", "Threads, memory and activity, in a window", "cloud", "no endpoint configured", "no model". Against the design doc's section 8 list the extras are "Open the full window" and "Threads, memory and activity, in a window" (the sidebar chat's hand-over button) and the old welcome notice.

## (D) steps

- D1 done: `keybinds.lua:47`; Super+Alt+A and Super+Shift+I gone; waffle alias at `WaffleActionCenter.qml:88-94`.
- D2 done: `AssistantButton.qml`, opens the window, dot as specified.
- D6 done: nothing docked; the loss is accepted.

## Deviations and things to know

- **`/help` lists the commands; the keys sheet is F1.** The job says `/help` opens the sheet. In the chat as it is (out of scope to change), `/help` prints the command list into the transcript and the keyboard help sheet opens on F1 or the composer's keyboard button. The test checks both as they are, and the Escape order (sheet first, then the window) on the F1 sheet. `window-help` shows the `/help` list; `window-help-keys` shows the sheet.
- **The composer's "Open the full window" button (`open_in_full`) is gone** (`ChatComposer.qml`, was :363-371). It handed the sidebar's chat to the window; inside the window it would open the window it is in. Its two strings are orphaned (listed above).
- **`Ctrl+Tab` passes through the composer** (`ChatComposer.qml:190`): Tab without Ctrl still moves to the transcript. Without this, Ctrl+Tab in the composer never reached `IntelligenceContent`'s pane switch.
- **`IntelligenceContext.openChat()`** (`IntelligenceContext.qml:26-31`) is new: place -1, pane 0, open. The island's "Open in window" calls it, so the hand-over lands on Chat at the newest message whatever pane the window was left on.
- **`Math.min(920, root.width)` is a literal**, carried with its comment from the base `ChatPane.qml`. There is no Appearance token for a reading-column width.
- **`Intelligence.qml:14` `readonly property var window: panel`**: added so the test can reach the window. A `Scope`'s `children` cannot be walked from QML here. `Island` exposes `window` the same way.
- **`ScreenCorners.qml` `fire()`**: see "A bug the move exposed". `?.()` on an arrow function held in a property silently does not call it in this Qt.
- **The test drives Super+A's dispatcher, not the key.** wtype's keys never reach a compositor bind in the nested Hyprland. The test checks that `SUPER + A` is registered with the dispatcher and the description, then runs that dispatcher. A note records that the typed chord left the window shut.
- **Network and model fences in the test:** a loopback fixture speaks the OpenAI stream on 127.0.0.1; a `curl` shim (`test_assistant_window.sh:113`) lets only the fixture's port through, so the window's local-model refresh cannot wake this machine's own server on 9379; `HOME`, `XDG_*` and the bus (`private-bus.conf`) are private. The shot tools carry the same `curl` shim and an `ollama` stub. The fixture answers `GET /models` so the status line shows the model as reachable.
- **Docs beyond the job's list:** `docs/manual/README.md` (chapter 09's one-line summary said sidebar), `docs/manual/01-coming-from-mac-or-windows.md:59` ("the sidebars"), and in `docs/navigation.md` the island paragraph's "closes neither side panel", which became "does not close the right panel".
- **Shots, how they were taken:** see "Screenshots". The tour was driven by clicking Next, because the search step takes the keyboard. The 1366x768 model picker was shot in Hyprland at that size, because the KWin session has neither a virtual keyboard (wtype) nor a virtual pointer to open the picker with.
- **A crash under this uid during the work: please check the live desktop.** Early on, a one-off offscreen `/usr/lib/qt6/bin/qml` run, which I made to check a QML snippet, crashed. `coredumpctl` shows `Thu 2026-12-03 00:11:22 +07 ... SIGSEGV ... /usr/lib/qt6/bin/qml`, no core kept. It ran under the real uid, so the live desktop may have shown a crash notice for it. I did not repeat it; every later check ran in the nested sessions.
- **An early shot session without the curl fence.** The commit-1 hyprshot of the left sidebar ran before I added the `curl` shim to the shot tools. At that time the host's `litert-lm` service was active on localhost, so that nested shell's status bar may have probed it, on loopback only. Nothing in a test ran unfenced. Every later shot session used the fixture and the shim.

## Not done

- **"One model picker on screen, in the status line": not met as written.** The title-bar chip is gone, but the composer row keeps its model indicator, "Fixture Model" in the shots (`ChatComposer.qml:326-332`). It is the chat's own, unchanged from base, and opens the same picker as the status line. The job puts "cutting anything from the chat itself" out of scope, so I left it. One line deletes it, if the lead wants the status line as the only way in.
- **"`/help` opens the sheet": not as written.** In the chat `/help` lists the commands, and F1 (or the composer's keyboard button) opens the sheet; changing that would change the chat. The test checks the behaviour as it is: `/help` lists, F1 opens the sheet, Escape closes the sheet, then the window.
- **Translations.** I did not edit `translations/*.json`, as the contract says. The two added strings ("Open in window" and the reworded welcome notice) have no translations. Any of the 16 orphaned strings that the JSON holds are still there. The tour's steps have never had translation keys, before or after.
- **Strings outside my files that still put the assistant in a sidebar**, left alone because they are not in the job's file list:
  - Settings: `GeneralConfig.qml:169` "Type /key on the sidebar for instructions."; `BackgroundConfig.qml:295` "...set Gemini API key on the left sidebar first."; `AiConfig.qml:338`, a Settings > AI section titled "Sidebar", and its header comment at `:9`; `interface/LockScreenSection.qml:113` "...your browser and AI sidebar anyway".
  - The installer, which users see: `sdata/install/setups/ai.sh:17,35,37,81` ("the sidebar answers offline...", "the sidebar stays on its remote model").
  - Comments: `defaults/ai/README.md:29` and `dots/.local/bin/koompi-settings:22`.
  - `interface/SidebarsSection.qml:68` still says corners open "sidebars". After this branch only the right corner opens anything.
  - Each settings string changed is one more translation key added and one orphaned.
- **The live desktop.** Nothing was deployed, and nothing here shows the live desktop works. Every check ran in a nested Hyprland or KWin session with a private HOME, runtime dir and bus. One thing did touch this uid: the offscreen `qml` crash described under "Deviations". Deploying needs the founder's go-ahead, and the session must be unlocked, because `setup update` restarts qs.
