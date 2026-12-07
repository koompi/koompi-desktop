# O. One notice, in one place

Added 2026-12-04. Dispatch only after N (the island) and H (the right panel) have landed: it edits `island/peek/**` and reads the panel's list.

## Why

The founder, 2026-12-04: "make sure the notifications isn't redundant. it should be only one and minimal. if there are more than one, then remove all, keep only one. Before design and keep anything, ask what would Steve Jobs do?"

What there is today: a toast stack in the corner (`modules/koompi/notificationPopup/NotificationPopup.qml`, a list, so several at once), the island's peek (`island/peek/**`: volume, brightness, layout, messages), the bell's dot, the list in the right panel with a System group, and shell events that speak twice (a pomodoro phase peeks and also sends a notification, `services/TimerService.qml:66`; `docs/navigation.md:72` says so).

## The answer to the founder's question (the lead's decision)

He would ask what the person needs at the moment something happens: to know it, once, without moving their eyes or their hands, and to find it again later. So: one moment, one place, one line.

- **Arrival:** a notification is one peek from the island, under the middle of the bar: the app's icon, its name, one line of the summary. One at a time. A second that arrives while one shows replaces it and the peek says "+1" (then "+2"); nothing stacks. It leaves by itself; a click opens what it is about; `Super+,` dismisses it. Critical ones stay until acted on or dismissed.
- **Afterwards:** it rests in one list, under the bell in the right panel, and the bell's dot is the only standing mark. No other badge, count or history anywhere.
- **The corner toast stack goes.** With no island on a screen (vertical bar, island off), the same single line shows as one small card at the top centre, one at a time, by the same rules; not a stack.
- **One voice per event.** Where the shell itself already shows a peek for something (a pomodoro phase, volume, brightness, a layout change, protection), it sends no notification for the same event; where it only needs to be found later, it goes to the list without a peek. List every `notify-send` the shell makes (`services/**`, `modules/koompi/**`, `dots/.local/bin`, the Hyprland scripts) and say for each: peek, list, both (with the reason), or removed.
- **Do Not Disturb:** nothing peeks; everything goes to the list; critical still peeks.
- **Minimal:** the peek has no buttons unless the notification has exactly one action, which is then the click. Actions and the body live in the list.

## Owns

`modules/koompi/notificationPopup/**`, `island/peek/**`, `services/Notifications.qml` (396 of 400 lines: new behaviour in a new file), the `notify-send` call sites in `services/**` you change, `tests/test_notification_*.sh` except the right panel's room assertions, new `tests/test_one_notice.sh`, the manual's notification page. Not yours: `sidebarRight/**`, `controlCenter/**`, `translations/`, `docs/navigation.md` (write the replacement for line 72 and the toast rows in your report).

## Acceptance

Five notifications in two seconds: at no frame is more than one notice on screen; the last shows "+4"; all five are in the list, in order. A pomodoro phase end: one peek, no list entry (or one list entry, no second peek: say which and why). DND on: no peek, five in the list. A critical one stays. No island: one card, top centre. Motion per the contract. The peek never covers the island's open page controls (it waits or shows in the page's header: decide and show it).
