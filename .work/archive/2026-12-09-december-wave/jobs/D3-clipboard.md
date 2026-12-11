# D3: clipboard history pastes, and keeps no secrets

Contract: `.work/jobs/CONTRACT.md`. Handoff dir: `/home/userx/.tmp/D3-handoff/`.

## Why (checked by the lead)

- **History lives in one place.** Clipboard history is the `;` scope of the one search under the logo, and `Super+V` opens it.
- **Enter only copies.** `services/launcherSearch/ClipboardRows.qml:53-56`: `execute` calls `Cliphist.copy(entry)`, and the person then has to paste themselves.
- **Secrets are stored.** `dots/.config/hypr/hyprland/execs.lua:21-22` runs `wl-paste --type text|image --watch cliphist store`, which stores everything, including copies a password manager marks with `x-kde-passwordManagerHint` (KeePassXC, Bitwarden, 1Password do).
- **Paste code exists, but only uses Ctrl+V.** `services/Cliphist.qml:15` has `pressPasteCommand` (`ydotool` Ctrl+V), used by paste-many at :91 and :101. Ctrl+V does not paste in a terminal.

## The job

1. **Enter pastes.** In the `;` scope, Enter puts the entry on the clipboard, closes the apps column, waits until the window that had focus before has it again, and pastes it there. Shift+Enter keeps today's copy-only behaviour, and the row's Copy action stays.
   - **Pick the key that pastes in every common app**, and prove it in a nested session: WezTerm (the default terminal), a GTK text field, a Qt text field, and Chromium or Electron if they are installed.
   - **Shift+Insert.** Omarchy uses it, after setting both the clipboard and the primary selection, because some terminals paste the primary selection on Shift+Insert. If one key fails somewhere, choose by the focused window's class (terminal classes get Ctrl+Shift+V), and say why.
   - **Images** paste too where the app takes them.
   - **No focus**: if focus does not come back in time, or there is no window, nothing is typed anywhere.
2. **Secrets are never stored.** Replace the bare `cliphist store` watches with a small wrapper. It skips any offer whose MIME types include `x-kde-passwordManagerHint` with value `secret`, checked with `wl-paste --list-types` or the type itself, and stores everything else as before. Existing history is left as it is.
3. **The words.** The hint row or footer in the `;` scope says Enter pastes and Shift+Enter copies, in plain words. List the strings; D2 owns the translation files.

## Owns

`services/Cliphist.qml`, `services/launcherSearch/ClipboardRows.qml` and the `;` scope's footer or hint QML, the `cliphist store` lines in `execs.lua`, a new script under `dots/.local/bin/` or `dots/.local/share/koompi/libexec/` (the skill says which), `docs/navigation.md` (the clipboard row), and tests.

## Done when

- A nested test copies text, opens the `;` scope with real keys, presses Enter, and sees the text arrive in the window that was focused before. The test fails on the old code.
- A test offers a secret through `wl-copy` with the password-manager hint type, and shows cliphist does not store it, while an ordinary copy is still stored.
- Nested shots, light and dark, show the scope's footer with the new words.
