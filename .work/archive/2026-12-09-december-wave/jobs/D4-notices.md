# D4: notices hold back over fullscreen, and Do Not Disturb means it

Contract: `.work/jobs/CONTRACT.md`. Handoff dir: `/home/userx/.tmp/D4-handoff/`.

## Why (checked by the lead)

`services/notice-rules.js:10-15`, `peeks(level, silent, panelOpen)`, decides whether a notice peeks under the bar:
- it never peeks with the right panel open;
- a low-urgency notice never peeks;
- under Do Not Disturb (`silent`), **any critical notice** still peeks.

`services/Notifications.qml:206` calls it. Nothing holds a peek back over a fullscreen video, a presentation or a game. Any app can mark its messages critical and break through Do Not Disturb.

Omarchy 4.6 holds notices on a display showing a fullscreen window (#20587). Its Do Not Disturb lets through only its own confirmations, alarms and verification codes. ("Critical alone is not enough": their `docs/notifications.md`.)

## The job

1. **Over fullscreen:** a notice does not peek on a screen that is showing a fullscreen window.
   - **Reuse the shell's one fullscreen check.** It already hides the island's tab, the corners and the wallpaper under a covering fullscreen window, shown special workspace included. `grep -rn` for it from `9b874f514`; do not write a second one.
   - **Held notices** still go to the right panel's list. The bar's unread dot shows they arrived. Nothing peeks late when fullscreen ends.
   - **The only exception** is the desktop's own critical notices (item 2's list).
2. **Do Not Disturb lets through only a short list.** Peeks allowed:
   - the desktop's own critical notices: battery critical, a failed update, a security prompt; the session's own sender, the "System" group;
   - the island's timer and alarm ending.
   Everything else waits in the list, critical or not. Find how the desktop's own notices are told apart today (app name, the System group, `koompi-notify-send`), and use that rather than inventing a new marker. If none is reliable, add one in the one sender the desktop uses, and say which.
3. **Show the rule in Settings.** The Do Not Disturb toggle's description says it in plain words, if it has a description. List the strings; D2 owns the translation files.
4. **Update the spec:** `docs/navigation.md`'s notification lines.

## Owns

`services/notice-rules.js`, `services/Notifications.qml` (the `peeks` call and what it is given), the sender marker if one is needed, `docs/navigation.md` (notification lines), and tests (`grep -l notice-rules tests/*.sh`).

## Done when

- Unit tests for `notice-rules.js` (follow the existing ones) cover each case:
  - a fullscreen screen holds a normal notice and a critical app notice, and lets the desktop's own critical through;
  - Do Not Disturb holds an app's critical notice and lets the timer's end through.
- A nested test with a fullscreen window shows no peek for an app notice, and the notice is in the panel's list.
- Both fail on the old code.
