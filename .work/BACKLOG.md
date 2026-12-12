# Backlog: the global menu like a Mac's

Opened 2026-12-12 on the founder's "go" ("it should be like MacOS"; "use our style now. when open Dolphin the global menu is nice"). Rules for workers: `jobs/CONTRACT.md`. Fable's review is summarised there.

## Baseline

- **Full suite on dev `89efe8c11`** (item 9 merged): 307 passed, 2 skipped (hypridle live lock, kiri dictation), 1 failed: `launcher_card` (known flake; the pre-item-9 base fails it 6 of 7). Since then only `59a013c74` (roadmap, archive).
- **CI on GitHub** on `89efe8c11`: 176 passed, 134 skipped, 0 failed, dev and main.
- **Known flakes:** `test_launcher_card`; `test_overview_tiling`; `test_search_quicklook`; `test_lazy_surfaces`; `test_one_notice`'s Reduce Motion fade; `test_keyboard_bar_search_overview`'s tray Escape; a probe shell that vanishes with nothing in its log.

## Jobs

| Job | What | Owns (main paths) | State |
|---|---|---|---|
| G1 | App and Window menus for every app, our style kept, both monitors | bar/ActiveWindow.qml, GlobalMenu*.qml, WindowActionsMenu.qml | dispatched |
| G2 | Menu daemon as a user service over a socket, before login apps | globalmenu/, GlobalMenuService.qml, setups/globalmenu.sh, the unit | dispatched |
| G3 | Spike: Chrome's menus through the KDE appmenu protocol (Hyprland plugin) | nothing; scratch | dispatched |

## Log

- 2026-12-12 lead: decided with Fable: three jobs as above. The founder's word overrides Fable's "drop the title line": the Dolphin look stays (name over title, titles on the name's row). The name opens the App menu (About, Hide if one exists, Quit); a Window menu takes over the window actions and lists the app's windows. The daemon becomes a user unit now (the menu half of N5). Chrome needs a C++ Hyprland plugin, the one exception to the Rust rule; spike before committing.
