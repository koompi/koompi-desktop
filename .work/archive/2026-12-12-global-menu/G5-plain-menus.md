# G5. An app with no menu of its own still gets File, Edit, View and Help

Rules: `jobs/CONTRACT.md`. QML only.

## Why

The founder, at herdr after the deploy (2026-12-12 20:00): "herdr only show Window. Not good. Fix it." Today an app that exports no menu reads `**Herdr App**  Window`. On a Mac every app has File, Edit, View, Window, Help.

## Facts the lead checked

- Our menus: `modules/koompi/bar/AppWindowMenus.qml` (`row()` :59 places Window; `appEntries`, `windowEntries`, `run()`; ids start `ours:`), `GlobalMenu.qml` sends `ours:` ids to `appMenus.run`.
- Sending keys: `services/Cliphist.qml:127-137`: `terminalClass` regex, and `hl.dsp.send_shortcut({ mods, key, window = "address:..." })` with letters by key code (`code:55` is V) so a Khmer layout still works; it waits until the shell has let go of the keyboard and the window has it again (`pasteWait`, :148). Reuse that wait; do not invent a second one. Trap from `docs/navigation.md`: after send_shortcut the window stays on the Latin group until a modifier moves; check what Cliphist does about it.
- herdr: `~/.config/herdr-app/keys.json` (read only) binds ctrl-shift-c/v copy/paste and ctrl-= / ctrl-- / ctrl-0 zoom; ctrl-shift-n is its own "new space", ctrl-shift-z its pane zoom. Desktop entry `Categories=Development;` only, class `herdr-app`.
- The cheatsheet IPC target has `toggle`; the manual documents Super+/ for it.
- Already merged on dev: the window title now runs under the menu titles (`839a8d1e9`; `tests/test_globalmenu_mac.sh` checks it).

## Decided (the lead with Fable)

Only when the app exports nothing, the row is: **Name**, File, Edit, View, Window, Help. App menu and Window stay exactly as they are. Apps that export menus are unchanged (no synthesized titles).

Two classes: **terminal** = desktop entry Categories has TerminalEmulator, or class matches Cliphist's `terminalClass` or `herdr-app` (one shared test, move it where both use it), or a window with no desktop entry at all (the safe set). **Other** = the rest.

| Menu | Item | Terminal | Other |
|---|---|---|---|
| File | New Window | launch its desktop entry again (hidden when it has none) | same |
| File | Close Window | the existing close action, Super+Q | same |
| Edit | Undo | left out (Ctrl+Z suspends a job) | Ctrl+Z |
| Edit | Cut | left out | Ctrl+X |
| Edit | Copy | Ctrl+Shift+C | Ctrl+C |
| Edit | Paste | Ctrl+Shift+V | Ctrl+V |
| Edit | Select All | left out (Ctrl+A is line start) | Ctrl+A |
| View | Zoom In | Ctrl+= (kitty: Ctrl+Shift+=) | Ctrl+= |
| View | Zoom Out | Ctrl+- (kitty: Ctrl+Shift+-) | Ctrl+- |
| View | Actual Size | Ctrl+0 (kitty: Ctrl+Shift+Backspace) | Ctrl+0 |
| Help | Keyboard Shortcuts | the cheatsheet, Super+/ | same |

Each item shows the chord it sends, in the existing shortcut column. Letters and digits by key code. Check kitty's default zoom chords in its own docs (`man kitty.conf` or `/usr/share/doc/kitty`), not from memory. No Redo, no Fullscreen in View (it is in Window), no manual item until the shell has an opener.

If AppWindowMenus.qml would pass 400 lines, put the plain menus in a new file beside it.

## Owns

`modules/koompi/bar/AppWindowMenus.qml`, a new file beside it, `GlobalMenu.qml` and `ActiveWindow.qml` only where needed, `services/Cliphist.qml` only to share `terminalClass` and the wait, `docs/navigation.md` (global menu lines), `tests/test_globalmenu_mac.sh` and the keyboard bar tests where their expected stops change (`tests/test_keyboard_bar_search_overview.sh`, `tests/keyboard-bar-session.sh`), `tests/test_launch_identity.sh` / `test_group_identity.sh` if they assert a row.

## Done means

- In `test_globalmenu_mac.sh` (nested, real shell and daemon): kitty reads `["Kitty","File","Edit","View","Window","Help"]`; its Edit is exactly Copy, Paste; Paste sends the chord (kitty running `sh -c 'read -r l; printf %s "$l" > $OUT'`, `wl-copy` a line, choose Paste, the file holds it); Zoom In changes kitty's font size or at least sends its chord (find a way to observe it); Help opens the cheatsheet; Dolphin still reads its own titles with no synthesized File; a non-terminal with no menu (find one installed, or a tiny GTK4/Qt test window with no menubar) gets Undo/Cut/Select All. Fail before, pass after.
- Every existing check in the test still passes (adjust the ones whose expected row changes, and say which). Note: when this test added a window and closed it before the first kitty, the next kitty came up with Fullscreen checked in its Window menu; find out why (a real bug in Fullscreen's checked state, or a fullscreen left on the workspace) and fix or report it.
- Shots read: kitty's row and each new menu, dark and light; the herdr-like row. No binding loops; file limits held.
- Strings listed (File, Edit, View, New Window, Close Window, Undo, Cut, Copy, Paste, Select All, Zoom In, Zoom Out, Actual Size, Keyboard Shortcuts); reuse existing keys where they exist.
