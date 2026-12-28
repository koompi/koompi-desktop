# Backlog: the global menu's closing pass

Opened 2026-12-13 after Fable's second review of what shipped (the campaign itself is in `archive/2026-12-12-global-menu/`). Rules: `jobs/CONTRACT.md`.

## Baseline

- Full suite on dev `b799ad92d`, 2026-12-27: 324 passed, 1 skipped, 5 failed: `launcher_card`, `right_panel_flush` and `island_dictation_session` every time, `displays_scale` and `power_key` once, under load. No full run since. On branch `test-screen`, 2026-12-28, one test at a time: the three run 3 of 3 without a failure, and so does every other test on the nested harness, once each. The faults were in the tests, but for one: the launcher's first frame after a key is late in power-saver, 60 to 83 ms against 50. It is not judged there, so `run.sh` counts `launcher_card` as skipped, not passed, and `island_dictation_session` too, without `KIRI_BIN`.

## Jobs

| Job | What | Owns | State |
|---|---|---|---|
| G6 | Quit scoped to one process; payload names its window (no stale or plain row, no stale click); honest plain menus; socket retry; plugin defers announceAll | bar menu QML, GlobalMenuService.qml, globalmenu/, plugins/koompi-appmenu/bus.cpp | dispatched |
| G7 | The dropdown in the island's shape: one shape moved to the bar, fillets on the bar, clean rows, no pill while open, reveal without replay on title switch | GlobalMenuPopup/Entry/Button/GlobalMenu.qml, bar/BarDropShape.qml (from island/IslandShape.qml), three island tests' type names | merged a2a52e935 |

## Log

- 2026-12-13 lead: Fable's review ranked eight findings. Lead confirmed by reading: Quit closes every window of the app's class (`AppWindowMenus.qml:55,213`), and the shell's `onError` starts the child daemon without arming the reconnect (`GlobalMenuService.qml:122-128`). Steps 1-4 of the review as G6; 5-8 to TODO.
- 2026-12-14 lead: Rithy asked for the dropdown in the island's shape (inverted curves, clean). Fable's design checked by reading (island imports bar so the shape moves to bar; three island tests find it by type name; `GlobalMenu.qml` at 381/400; title veil and the rebuild on switch as cited). Written as G7, to start after G6 merges.
- 2026-12-14 lead: Rithy: "still not circle curve in." G6 touches no popup or island file, so G7 runs now beside it, with its own test file.
- 2026-12-14 lead: G7 merged (a2a52e935). Lead re-ran test_globalmenu_shape (32 ok, none skipped), test_bar_menu_glass, the three island tests, test_globalmenu_mac, file_length, private_bus, translation_keys, nested_quiet: all rc 0. Joint crops looked at: the dropdown's concave fillet matches the island's. Left over: the app name's plate when its App menu opens (ActiveWindow.qml:127, G6's file), after G6.
