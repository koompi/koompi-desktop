# G6. The global menu's closing pass

Rules: `jobs/CONTRACT.md` (its Fable review section is the first campaign's; the review below replaces it). Rust in globalmenu/, C++ only in the plugin.

## Fable's second review (2026-12-13), the four to fix

1. **Quit closes every window of the class.** `modules/koompi/bar/AppWindowMenus.qml:55` gathers windows by app key; `:213` closes them all, so "Quit Kitty" closes every kitty process on every desk. Quit must close only the windows of the target's own process (same pid). Close-to-tray apps not quitting is acceptable. (Lead confirmed by reading.)
2. **Stale or plain row after a focus change.** The daemon's payload names no window (`globalmenu/daemon/src/main.rs:111-118`, `services/GlobalMenuService.qml:87-92`); for the debounce plus fetch (up to 3 s on a hung app, `core/src/lib.rs:20`) the previous app's titles sit under the new name, and a click activates the previous app's item because the generation still matches. The plain row (`AppWindowMenus.qml:74-75`) also shows first for a slow-registering app, then swaps. Fix: the payload carries the window address it is for; the shell shows only the name and Window until a payload for the focused window arrives, and the plain row only after about 250 ms with none; an activate for a window that is no longer focused is refused (daemon side).
3. **Honest plain menus.** Close in one place: File > Close Window when the plain File shows, Window > Close otherwise. Hide shows Super+Alt+S if that is really what it does (check the bind); Quit shows its shortcut if one exists. View only for apps known to zoom (terminals and browsers by an allow-list); no View otherwise. The bold name comes from the desktop entry's Name when there is one ("Herdr", not "Herdr App"), as About already does — check `ActiveWindow.qml:39` and what else reads the name (the launcher identity, tests) before changing it.
4. **Socket retry.** `GlobalMenuService.qml:122-128`: `onError` starts the child daemon but never arms the reconnect, so a shell started before the unit stays on its child for good while the unit takes the name. Keep retrying the socket while on the child (stop the child once connected; never two registrars). And the plugin re-enters sd-bus: `plugins/koompi-appmenu/bus.cpp:101-107` runs `announceAll` inside `sd_bus_process` and `call()` pumps again (`:143`); defer the announce out of the callback (e.g. an idle source on Hyprland's event loop).

## Owns

`modules/koompi/bar/AppWindowMenus.qml`, `AppPlainMenus.qml`, `ActiveWindow.qml`, `GlobalMenu.qml`, `services/GlobalMenuService.qml`, `globalmenu/`, `plugins/koompi-appmenu/`, `docs/navigation.md` (global menu lines), `tests/test_globalmenu_mac.sh`, `tests/test_globalmenu_service*.sh`, `tests/test_appmenu_plugin*.sh`, `globalmenu/tests/`, plus any test whose expected app name changes with step 3 (say which).

## Done means

- Each step has a check that fails before and passes after: two kitty processes, Quit one, the other survives; a delayed registrar shows no plain titles and no stale click (daemon conformance plus the Mac test); the plain menus' assertions and shots (herdr, kitty, a non-terminal, Dolphin unchanged); the unit started after the shell gives `qs ipc call globalmenu menus` = `socket`; the plugin test with two menus and a registrar restart.
- cargo tests, conformance, test_globalmenu.sh, test_globalmenu_mac.sh, the service and plugin tests pass; file limits held; strings listed.
