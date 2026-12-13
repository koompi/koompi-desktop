# G1. Every app gets a Mac menubar, in our style

Rules: `jobs/CONTRACT.md`. QML only: no new program.

## Facts the lead checked

- `dots/.config/quickshell/koompi/modules/koompi/bar/ActiveWindow.qml` (354 lines) draws the identity (bold app name over the dimmed window title, `:176-219`) and the menu titles on the name's row (`:224`, hidden when `menuItems.length == 0`).
- Clicking the app name opens window actions (`GlobalMenuPopup.qml`, 362 lines; `WindowActionsMenu.qml`). Nothing says so.
- On the second monitor the bar shows that monitor's biggest window with no menu (`ActiveWindow.qml:30` and `:224`, `focusingThisMonitor`).
- Live: Chrome, herdr and kitty show only name and title; Dolphin shows the look the founder likes (`/home/userx/.tmp/gm-review/shots/1-dolphin.png`).

## Decided (the lead with Fable; the founder: "use our style ... when open Dolphin the global menu is nice")

1. **Keep the Dolphin look**: logo, bold app name with the window title dimmed under it, the menu titles on the name's row in the existing `GlobalMenuButton` style. Do not restyle it; the window-title line stays.
2. **The bold name is the App menu, always**: About <App> (name, icon and version where the .desktop entry or package gives them), Hide <App> (only if the desktop has a minimise/hide already; check the hypr binds and the shell, do not invent one), Quit <App> (close every window of that app). Quit is last, after a separator.
3. **A Window menu, always**, after the app's own titles and before the app's Help if it has one: Fullscreen, Float, Pin, Move to workspace ▸, a separator, then the app's windows by title (the focused one checked; a click focuses it). It takes over what clicking the name opens today, so there is one way in. If the app exports its own Window title, ours is merged into it (one Window title, never two).
4. So an app that exports nothing reads `**Herdr App**  Window`, and Dolphin reads `**Dolphin**  File Edit View Go Tools Settings Window Help`.
5. **Second monitor**: show the focused app's name and titles there too, dimmed and still clickable, as a Mac does with menu bars on every display.
6. **Keys**: Super+B and the arrows as today; Left/Right cross App, the app's titles and Window as one row.
7. Nothing focused: unchanged.

## Owns

`modules/koompi/bar/ActiveWindow.qml`, `GlobalMenu.qml`, `GlobalMenuButton.qml`, `GlobalMenuEntry.qml`, `GlobalMenuPopup.qml`, `WindowActionsMenu.qml`, new QML beside them, `docs/navigation.md` (the global menu lines), the file-length allow list for these files, new `tests/test_globalmenu_mac*.sh`, and changes to `tests/test_globalmenu.sh` where its expectations change. **Not** `services/GlobalMenuService.qml` or `globalmenu/` (G2 owns the transport); read `menuItems` and send commands through the service's existing API. If you need a service change, write the exact edit in your report.

## Done means

- A nested test (real shell, real daemon) that fails today: kitty focused gives the titles `[<App>, "Window"]`; Quit from the App menu closes it; the Window menu lists its windows and Move to workspace works; dolphin gives its own titles plus one Window title before Help.
- A two-output nested shot showing the dimmed row on the other output.
- Shots read in full: kitty, dolphin, each menu open, both outputs, dark and light scheme. No binding loops; file limits held.
- Strings listed (About, Hide, Quit, Window, Fullscreen, Float, Pin, Move to workspace, ...); check which already exist in the translation files and reuse them.
