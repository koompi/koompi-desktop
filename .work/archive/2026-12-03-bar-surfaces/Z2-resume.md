# Z2 resume note: the assistant window and Settings by keyboard (paused 2026-12-05)

The work is paused by the coordinator. Nothing is left uncommitted. The last commit is a `wip:` commit holding the unfinished test work. Nothing was pushed or deployed, and nothing touched the live session.

- Worktree: `/home/userx/workspace/koompi/koompi-desktop/.claude/worktrees/agent-a80df98a016107d7d`
- Branch: `z2-keyboard-assistant-settings`
- Base: `cd5bd399e` (main)

QML paths below are relative to `dots/.config/quickshell/koompi/`.

## Status of the eight items

| # | Item | Status |
|---|------|--------|
| 1 | Assistant Tab loop, Shift+Tab, Enter / Shift+Enter | done and tested |
| 2 | Code and read-only text pass Tab; Copy, Allow/Reject by key; Up/Down between messages | done and tested; delete-by-key is done, but its test step needs fixing (see Next steps) |
| 3 | Island Ask and the left sidebar (shared aiChat) | done; regression runs not done |
| 4 | Settings: list on open, Enter/arrow into the page, Tab loop, Escape, Ctrl+PageUp/PageDown | done and tested |
| 5 | Enter commits one-line values; multi-line keep Enter | done and tested |
| 6 | Press-only buttons answer Enter/Space | done; mostly tested |
| 7 | ConfigSwitch one stop; focus after clear/remove | done and tested |
| 8 | Walk every Settings page, list unreachable controls | done (survey); one recheck pending |

### 1. Assistant Tab loop (done and tested)

The window walks Tab itself. Qt's own walk let each focused control handle Tab, so the order followed the item tree, not the window.

- `modules/koompi/aiChat/focus.js:1-87` (new): `isStop` :9, `collect` :16, `place` :31, `next` :41, `focus` :58, `pass` :68, `direction` :81.
- `modules/koompi/intelligence/IntelligenceContent.qml`:
  - `stepFocus` :89 walks `chat.tabGroups(from)`, then the rail, then the header.
  - `typing` :106, `tabFrom` :107.
  - Window `Shortcut`s for Tab :112 and Shift+Tab :119. They are disabled while a field is being typed in, so the composer's own handler runs.
  - `resting` :134 and `onFocusedItemChanged` :142: keys that drop out of a message stay on that message (`list.keepFocus` :159).
- `modules/koompi/aiChat/AiChat.qml`:
  - `tabGroups` :72 is the order.
  - In `Keys.onPressed` :50, the Tab branch is gone. Space no longer jumps to the composer (`> 0x20`), so Space can press the focused button. Other printable keys still go to the composer.
  - `onModelPickerShownChanged` :252.
- `modules/koompi/aiChat/ChatComposer.qml`:
  - Walk handles :32-37.
  - `sendOrStop` :63 is one action for click, Enter, Space and the pointer.
  - :205-212: Tab takes the highlighted suggestion, otherwise it moves on. Shift+Tab moves back and no longer types a tab.
  - `onClicked` :350, :355.
- `modules/koompi/aiChat/composer/ChatStatusBar.qml`: the model name is a stop (:216-231): Enter or Space opens the picker, and it has a FocusRing. `modelButton`/`fixRow` :28-30.
- `modules/koompi/intelligence/ChatPane.qml:9-10` exposes `chatItem`.
- `modules/koompi/aiChat/composer/KeyboardHelpSheet.qml:20-24`: the help text is updated, with 3 new strings (below).

The Tab orders below are read by the test with real keys.

**Empty chat:**

1. composer
2. send
3. attach
4. model (routeModel)
5. starter
6. starter
7. starter
8. rail toggle
9. rail:Chat
10. rail:Threads
11. rail:Memory
12. rail:Activity
13. rail:Active Context
14. New chat
15. Close
16. back to composer

Shift+Tab walks the exact reverse.

**With a conversation** (send is no stop while the field is empty):

1. composer
2. attach
3. model
4. message:1 (the conversation: one stop)
5. Copy code
6. Save code to Downloads
7. Regenerate response
8. This is wrong
9. Copy message
10. Edit message
11. View Markdown source
12. Delete message
13. rail toggle
14. rail:Chat
15. rail:Threads
16. rail:Memory
17. rail:Activity
18. rail:Active Context
19. New chat
20. Close
21. back to composer

Shift+Tab walks the exact reverse. Enter sends; Shift+Enter makes a newline (test reading `shift_enter "hello\nx"`).

### 2. Reading, Copy, approvals, Up/Down (done and tested)

- `modules/koompi/aiChat/MessageCodeBlock.qml:283-296`: code is a Tab stop only while it is being edited. Read-only code passes Tab and Shift+Tab, and Ctrl+Tab stays with the window.
- `modules/koompi/aiChat/MessageTextBlock.qml:157-165`: answer text, the same.
- `modules/koompi/aiChat/ChatTranscript.qml`:
  - `tabChain` :40: the conversation is one stop, followed by the current message's controls.
  - `focusMessage` :55, `messageInView` :74, `takeFocus` :270.
  - `keepFocus` :274 (commit `0d32a3852`), `takeMessageFocus` :278.
  - `Keys` :285: Escape goes to the composer; Up and Down move between messages.
- `modules/koompi/aiChat/AiMessage.qml`:
  - :83-85: the delegate is no stop itself.
  - :203-213: a FocusRing round the message's words.
  - :526-533: after a delete by key, the keys go to the message now in its place.
- `modules/koompi/aiChat/activity/AgentActivityPanel.qml:87`: Cancel is a stop only while a run is in flight.

The test passes for:

- code Tab, Shift+Tab and Ctrl+Tab;
- Copy by Enter and by Space;
- Reject by Enter (the keys stay on `message:2`) and by Space;
- the Allow buttons are reachable.

The delete-by-key test step still fails; see Next steps 1.

### 3. Island Ask and the left sidebar (done, analysis only)

There is no left sidebar anymore. The island's Ask and LyricsAsk take only `ThinkingIndicator` from aiChat, and Z2 did not change it, so they behave as before.

`test_island_ask` and the other assistant regressions were queued, then cancelled at the pause. They have not been run.

### 4. Settings keys (done and tested)

- `modules/settings/SettingsKeys.qml` (new, 208 lines):
  - `pageStops` :36, `focusList` :53, `focusPageStop` :57, `enterPage` :66, `pageLoaded` :76.
  - `listKey` :84: Up/Down in the list, and Enter or Right into the page.
  - `leaveValue` :111: Escape leaves a field first.
  - `reveal` :120.
  - `keysFell` :156: the keys land on the nearest surviving stop.
  - Connections :176/:187/:201, and focus on the list on open (:200).
- `modules/settings/SettingsContent.qml`:
  - `SettingsKeys` :36.
  - Escape :47: leave a field, else close.
  - Page buttons: one list stop, `activeFocusOnTab: toggled || activeFocus` :188, with keys at :189.
  - Config-file button :209-210.
  - `onLoaded` :232.
- Ctrl+PageUp/PageDown are unchanged and tested (`ctrl_pgdn true 5 Displays`).

The Tab order on Interface, read with real keys (69 stops), runs:

1. the 20 glyph choices;
2. switch:Use macOS-like symbols for mods keys, switch:Use symbols for function keys, switch:Use symbols for mouse, switch:Split buttons;
3. Keybind font size, Description font size;
4. switch:Island, switch:Open on hover, switch:Show the KOOMPI mark under the bar, switch:Use Hyprlock, switch:Launch on startup;
5. Enrol fingerprint;
6. switch:Require password to power off/restart, switch:Also unlock keyring, switch:Center clock, switch:Show "Locked" text, switch:Use varying shapes for password characters, switch:Enable blur;
7. Extra wallpaper zoom (%), Timeout duration (ms);
8. switch:Windows, switch:Layers, switch:Content;
9. Rectangular selection, Circle to Search;
10. switch:Show aim lines;
11. Stroke width, Padding;
12. switch:Keep the right panel loaded, switch:Enable, switch:Hover to trigger, switch:Force hover open at absolute corner;
13. with vertical offset;
14. switch:Place at bottom, switch:Value scroll, switch:Visualize region;
15. Region width, Region height, Timeout (ms);
16. switch:Enable, switch:Use system file picker;
17. slider:Text size;
18. 7 font family fields;
19. then the window's own stops: rail toggle, Close, list:Interface, and back into the page.

Shift+Tab walks the exact reverse.

### 5. Enter in values (done and tested)

- `modules/common/widgets/MaterialTextArea.qml:52-63` (common): new `multiline` property, false by default. When it is false, Enter or keypad Enter emits `editingFinished` and types nothing.
- `modules/settings/AiConfig.qml:334-335`: `multiline: true` for the system prompt only, which keeps Enter as a newline.
- Every other MaterialTextArea is now one-line. That includes `welcome.qml:185` (the locale field).

Test readings: `ua_enter` (User agent: no newline in the field or the config, keys kept) and `prompt_enter` (the newline is kept).

### 6. Press-only buttons (done, mostly tested)

- `modules/koompi/aiChat/ScrollToBottomButton.qml:29-30`: `downAction` becomes `onClicked`, so the button answers Enter and Space. This one is untested.
- The send button (`sendOrStop`), the model name, the rail icons, New chat and the Settings rail toggle are tested.
- The other `onPressed` handlers in my areas are not buttons (the picker's outside MouseArea, GlobalShortcuts).

### 7. ConfigSwitch and focus after remove (done and tested)

- `modules/common/widgets/ConfigSwitch.qml:36-37` (common): the inner switch gets `focusPolicy: Qt.NoFocus`. The row is the one stop and wears the ring, and Space and Enter toggle it. Test reading: `interface_inner 0`.
- `modules/settings/ai/CustomEndpoints.qml:83,95` and `modules/settings/ai/ApiKeyRow.qml:78,90`:
  - Remove by key puts the keys on Cancel.
  - Cancel by key returns them to Remove.
  - After a confirmed remove or revoke, the keys go to the nearest stop that survives (`SettingsKeys.keysFell`).

### 8. Every Settings page (done by survey; one recheck pending)

The survey was probe-only, with per-workspace wallpapers and memory turned on; an earlier survey walked each page with real keys. On every page:

- the Tab order follows the visual order;
- no inner switch takes Tab;
- the key walk matched the stop list.

Stop counts:

| Page | Stops |
|------|-------|
| Quick | 12 |
| General | 11 |
| Bar | 24 |
| Background | 15 |
| Interface | 69 |
| Displays | 5 |
| Input | 6 |
| Shortcuts | 1 |
| Network | 2 |
| Bluetooth | 0 |
| Sound | 5 |
| Power | 8 |
| Privacy | 4 |
| Account | 2 |
| AI | 40 |
| Services | 20 |
| About | 8 |

Not reachable by key:

- **About:** three text links (koompi.com, the GitHub repo, "Based on illogical-impulse"). These are `PointingHandLinkHover` on rich text, so they are truly unreachable. The page's buttons cover Documentation, Issues and Discussions. Not fixed.
- **Shortcuts:** "Search shortcuts" is reachable but shows no FocusRing. MaterialTextField is in common and was left alone.
- **Background "Use global"** (×10) and **Network "Rescan networks"**: the survey flagged them, but both are disabled buttons. "Use global" is enabled only when the workspace has its own wallpaper. "Rescan networks" is enabled only with Wi-Fi on, and the fake has none. The same control type (Shuffle) is a stop when enabled.
  - The probe now skips controls inside a disabled ancestor (in the wip commit). The survey has not been rerun to confirm they drop out.

Out of scope (common or other owners):

- `ConfigSelectionArray` glyph choices are 20 separate stops; arrows within one group would be nicer.
- The ModelPicker's "Add a provider" is `NoFocus`.

## Next steps, in order

1. **Fix the delete step** in `tests/test_keyboard_assistant.sh:235-239`.
   - Cause: Tab into the conversation lands on the current message while it is in view (by design, `ChatTranscript.messageInView` :74). After the second approval, that is the answered card (`message:4`), not the newest. `tab_to "message:$((before-1))" 6` therefore runs past it, which gives `first_message railToggle`.
   - Fix: Tab until the focused item starts with `message:`, then press Up `before` times (Up clamps at 0).
   - Then run: `/home/userx/workspace/koompi/koompi-desktop/.work/tools/heavy.sh env -u HYPRLAND_INSTANCE_SIGNATURE NO_COLOR=1 bash tests/test_keyboard_assistant.sh`
2. **Squash or reword** the `wip:` commit once the test passes.
3. **Failing-on-base proof** with the final tests. Copy `tests/test_keyboard_*.sh` and `tests/qml/keyboard_*_probe.qml` onto a base checkout (`cd5bd399e`) and run both tests. The base runs so far used the earlier test versions and the probes without the Basic-style pragma.
4. **Nested regressions not yet run:** test_assistant_window, test_assistant_window_card, test_assistant_plain_lines, test_island_ask, test_displays_scale_nested. test_keyboard_foundation has run and passed.
5. **Rerun the static list after the last commits.** Before them, all passed except test_translation_keys, which fails on the 3 new strings.
6. **Shots:** retake them. The earlier light shots failed, and the probes then lacked the Basic style, which drew white text areas. The generator in the session scratchpad (`.../scratchpad/z2/make_shots.py`) now walks by name and has its crop bug fixed. Two usable dark crops are in `/home/userx/.tmp/Z2-handoff/shots/` (send and a rail icon, ring in the text colour).
7. **Rerun the probe survey** to confirm "Use global" and "Rescan networks" drop out of the unreachable list.
8. **Translations:** the lead adds the 3 new strings.

## Test output on hand

**test_keyboard_settings.sh on the branch:**

```
ok   Settings by keyboard: opening on the list, Up and Down, Enter into the page, one Tab loop in reading order through the page, the title bar and the list, a switch row one stop with Space and Enter, the rail toggle, Ctrl+PageDown, Enter in one-line values and in the system prompt, Escape, the keys after a remove, the ring dark and light
```

It passed three times; the last run used the Basic-style probe.

**test_keyboard_assistant.sh on the branch, last run (with keepFocus):**

```
FAIL: Up walks back to the first message: first_message read 'railToggle'
FAIL: Tab reaches a message's Delete: delete_focus read 'Copy code'
FAIL: a message deleted by key hands the keys to the one in its place: delete read '0 Copy code rings=1 ...'
```

All three come from the test step in Next steps 1. Everything before them passed, including:

```
reject_enter false 2 message:2 rings=1 shown=true colour=#e1e3e5 want=#e1e3e5 surface=14.33
card2 4 message:4
reject_space false 3
```

The earlier branch run, before the second-approval rework, passed the whole loop: `empty_forward`, `convo_forward`/`back`, the ring readings, and light mode.

**test_keyboard_foundation.sh on the branch:** exit 0. It covers the two common changes.

**Base (`cd5bd399e`), with the earlier test versions:**

- Settings:
  - opens on railToggle, not the list;
  - Down does nothing;
  - 2 inner switches take Tab;
  - Tab runs through all 17 list buttons;
  - Escape does not close;
  - Enter types `"z\n"` into User agent;
  - after a remove the keys sit on a hidden Remove; after a revoke, on a QQuickLoader.
- Assistant:
  - Tab from the composer always lands on `attach`;
  - code text traps Tab;
  - Copy and Reject are unreachable;
  - the conversation never reaches the rail.
- Both base runs exit 1. The logs are in the session scratchpad: `.../scratchpad/z2/settings-base.log` and `assistant-base.log`.

**Static tests, before the last two commits:** all passed except test_translation_keys:

- test_file_length
- test_settings_knobs_read
- test_qs_isolation
- test_manual_references
- test_private_bus

## New strings (translations/ is not mine)

- "Take the highlighted suggestion, or go to the next control"
- "Go to the previous control"
- "In the messages: the message above or below"

## Changes under modules/common/**

Both were needed for items 5 and 7. test_keyboard_foundation passes with them.

- `modules/common/widgets/MaterialTextArea.qml:52-63`: `multiline`, false by default. Enter commits a one-line value. This affects every MaterialTextArea, including the locale field at `welcome.qml:185`.
- `modules/common/widgets/ConfigSwitch.qml:36-37`: the inner switch has `focusPolicy: Qt.NoFocus`.

## Docs

- `docs/navigation.md`: the assistant keys; the Enter/multiline, ConfigSwitch and Settings keys under the panel contract.
- `docs/manual/09-the-assistant.md`: "Without the mouse".
- `docs/manual/11-settings-and-help.md`: a keys paragraph.
- In-app chords with modifiers are written in prose, because test_manual_references treats backticked chords as Hyprland binds.

## Commits (`cd5bd399e..z2-keyboard-assistant-settings`)

```
6baab5c01 wip: tests: the keyboard probes in the shell's controls style, the second approval by index
0d32a3852 assistant: an answered approval keeps the keys on its own message
c7b111aa4 tests: Settings by keyboard, driven by real keys
9c57382af docs: the assistant window and Settings by keyboard
356194d95 settings: a remove asked by key waits on Cancel
073033172 settings: the keys open on the page list and walk each page
eab87ca25 assistant: an approval answered by key leaves the keys on its message
6753401d3 tests: the assistant window by keyboard, driven by real keys
766c91c68 assistant: the keys sheet says what Tab, Shift+Tab and the arrows do now
91d79314e assistant: one Tab loop through the window, the conversation one stop
4b888d876 widgets: a ConfigSwitch is one Tab stop
8c75c7d2a widgets: Enter commits a one-line MaterialTextArea
```

## Not done or not possible

- The full regression list, the final base proof, the shots and the survey recheck were cancelled at the pause.
- No permission was refused during the job. Some compound shell commands were refused by the worktree-isolation check and were split into simple ones instead.
