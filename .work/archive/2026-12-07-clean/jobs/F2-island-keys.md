# F2: Ctrl+1 to Ctrl+5 do nothing on the live island

Off-wave, a live bug. Contract: `.work/jobs/CONTRACT.md`, except that this is a fix, not a deletion: "How to delete" does not apply, and the fix ships with a test that fails without it, driven by real input. Handoff dir: `/home/userx/.tmp/F2-handoff/`.

## The report

Rithy, 2026-12-07 ~16:45, on the live desktop: "Control+1 ... Control+5 not working with island". The island has five pages (Now Playing, Day, Timer, Ask, Translate); Ctrl and a digit should switch to the page at that place, also while typing (`IslandWindow.qml:124-139`, `handleKey`, on the `keys` FocusScope at :349-358).

## What the lead ruled out (read-only, live)

- The deployed `~/.config/quickshell/koompi/modules/koompi/island/IslandWindow.qml` is identical to the repo's; the live shell log has no island error.
- The compositor takes no Ctrl+digit: `hyprctl binds -j` has no bind with modmask 4 on 1-5 or `code:10-14` (only Super and Super+Alt). No input method runs (no fcitx, ibus, keyd).
- Keyboards: layouts `us,kh`, active keymap English (US).
- Rithy's island settings: `{"enable": true, "hoverOpen": true, "tab": true, ...}`; the bar is on top, Hug, no autohide; `policies.ai` is 1.
- `test_island_ask.sh` passes Ctrl+5/4/3 through `wtype` after opening the island over IPC; `test_island_page_switch.sh` calls `handleKey` directly. Neither opens the island the way a person does (a click on the tab, a hover on a chip and then a click inside, Super+M), and wtype brings its own one-group keymap.

## The job

1. Reproduce with real input in nested Hyprland (`hyprshot.sh`, or a test session like `tests/keyboard-bar-session.sh`, which clicks): the island tab on, `hoverOpen` on, a `us,kh` layout. For each way in, open the island, then press Escape, Left/Right, Ctrl+Tab and Ctrl+1 to Ctrl+5, and record which keys the island sees (`keys.Window.activeFocusItem`, whether the layer has keyboard focus: `hyprctl layers -j`, `activewindow`): the global (`hl.dsp.global("quickshell:...")` for Super+M and Super+O), a click on the tab, a hover on the media chip followed by a click inside the card, a click on a page-row mark, a page reached after a peek.
2. Find the cause. Candidates to prove or rule out: the window is already mapped as the tab at rest, so turning `keyboardFocus` from None to OnDemand on a press does not move the keyboard to it; the focus grab; a group-2 (kh) keysym when Ctrl is held; the focused item inside a page eating the key.
3. Fix it in the island's own files, the smallest change that makes every way in take the keys. Do not change which pages exist or their order. W1S (the wave 1 shell clean-up) may touch the same files: keep the diff tight.
4. A test that fails on the old code with real input (a real click or a real global, then real keys), and passes on yours. Run `test_island_shell.sh`, `test_island_ask.sh`, `test_island_page_switch.sh`, `test_island_tab*.sh` and your new test through `heavy.sh`.

Your report, as your final message: the cause with its evidence, the fix (file:line), the test's before and after output, the other tests' last lines, and what Rithy should try on the live desktop after the deploy.
