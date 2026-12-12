# Backlog: the global menu like a Mac's

Opened 2026-12-12 on the founder's "go" ("it should be like MacOS"; "use our style now. when open Dolphin the global menu is nice"). Rules for workers: `jobs/CONTRACT.md`. Fable's review is summarised there.

## Baseline

- **Full suite on dev `89efe8c11`** (item 9 merged): 307 passed, 2 skipped (hypridle live lock, kiri dictation), 1 failed: `launcher_card` (known flake; the pre-item-9 base fails it 6 of 7). Since then only `59a013c74` (roadmap, archive).
- **CI on GitHub** on `89efe8c11`: 176 passed, 134 skipped, 0 failed, dev and main.
- **Known flakes:** `test_launcher_card`; `test_overview_tiling`; `test_search_quicklook`; `test_lazy_surfaces`; `test_one_notice`'s Reduce Motion fade; `test_keyboard_bar_search_overview`'s tray Escape; a probe shell that vanishes with nothing in its log.

## Jobs

| Job | What | Owns (main paths) | State |
|---|---|---|---|
| G1 | App and Window menus for every app, our style kept, both monitors | bar/ActiveWindow.qml, GlobalMenu*.qml, WindowActionsMenu.qml | merged `0b058fbae` |
| G2 | Menu daemon as a user service over a socket, before login apps | globalmenu/, GlobalMenuService.qml, setups/globalmenu.sh, the unit | dispatched |
| G3 | Spike: Chrome's menus through the KDE appmenu protocol (Hyprland plugin) | nothing; scratch | reported: works; closed |
| G4 | Our own appmenu plugin (clean room), built by setup and a package | plugins/koompi-appmenu/, dist-arch/koompi-appmenu/, execs.lua plugin line | merged |

## Log

- 2026-12-12 lead: decided with Fable: three jobs as above. The founder's word overrides Fable's "drop the title line": the Dolphin look stays (name over title, titles on the name's row). The name opens the App menu (About, Hide if one exists, Quit); a Window menu takes over the window actions and lists the app's windows. The daemon becomes a user unit now (the menu half of N5). Chrome needs a C++ Hyprland plugin, the one exception to the Rust rule; spike before committing.
- 2026-12-12 lead: G3 reported. With hypr-appmenu in a nested 0.57.2, Chrome 158 exports `:1.40 /com/canonical/menu/1` (File Edit View History Tools Profiles Help; no Bookmarks, Chromium builds none), and with a `RegisterSurfaceMenu` method in our registrar our bar showed it and File > New tab worked (read `out3/2-chrome-file-open.png`: our style, shortcuts, greyed items). Obsidian (Electron 43) works through plain RegisterWindow once the global exists. The upstream plugin has no licence and kills Chrome when unloaded, so: G2 lands `RegisterSurfaceMenu` (proto.patch, before 1 fail / after 88 ok, re-checked in the logs), and G4, a fresh worker that has not read upstream, writes our own plugin from the KDE XML. Spike worktree and its 761 MB build copy removed.
- 2026-12-12 lead: G1 reported (`3ac696624`, `a7c77c402`, `effcdf961`, `899c4f577`). New AppWindowMenus.qml (App: About, Hide to the existing scratchpad, Quit; Window: Fullscreen, Float, Pin above others, Move to workspace, Close, the app's windows) and AppAboutCard.qml; WindowActionsMenu.qml deleted; the row shows on every output, dimmed off the focused one; entry width bug fixed (widest label was cut). test_globalmenu_mac: 20 ok after, 16 FAIL before. Read kitty Window menu, Dolphin App menu, kitty About (light), second output: our style kept. Accepted: Close stays in Window (only pointer way to close one window), Hide = scratchpad. Lead commit on the branch: its keyboard-test patch, BarKeys fallback `app`, tour text points at Window. New strings: About %1, Hide %1, Quit %1, Version %1, Help, and the tour body. Re-running its tests. Open: second-output dimming is subtle (inactive colour, 70%); Super+B moved focus to the pointer's window in nested (pre-existing exposure).
- 2026-12-12 lead: G1 re-checked: test_globalmenu_mac, test_keyboard_bar_search_overview, test_tour_words, test_file_length, test_globalmenu rc=0. Merged `0b058fbae`; 5 keys added to all 14 languages (`f81ee9312`).
- 2026-12-12 lead: G4 reported (`17eddc685`, `82ccc7806`, `465516c01`). Clean room from KDE's appmenu.xml (MIT, not LGPL) and Hyprland 0.57.2 sources. Found: Hyprland checks only the plugin API string ("0.2"), not the build (`PluginSystem.cpp:100`, read), so the plugin checks its own build and execs.lua loads only a build whose note matches `hl.version()`; the swipe plugin has no such check (not loaded live; TODO). Read protocol.cpp in full: no client resource destroyed, state never freed, RTLD_NODELETE, bus calls without replies. Lead commit `c0660d5a2`: koompi-desktop-hyprland depends on koompi-appmenu, plugins.md and navigation.md name it. Re-ran test_appmenu_plugin, _rebuild, _chrome (Chrome 158: `_File,_Edit,_View,Hi_story,_Tools,Profiles,_Help`), private_bus, swipe_plugin_rebuild, user_units_after_files, distro_recipes, file_length: rc=0. Merged. The bar needs G2's RegisterSurfaceMenu.
